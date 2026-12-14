# Herdr Claude restart: restart the OUTDATED Claude Code sessions of one machine (after an update).
#   -Machine ''        this computer (default); `laptop` etc. = a machine added with `hc machine add`
#   -Only <tab name>   test: touch only the tab with this name
#   -DryRun            report what would be restarted, change nothing
#   -Force             test: treat up-to-date sessions as outdated (use with -Only)
#
# A session counts as outdated when the version it reports (label cc.ver, set by
# ~/.claude/statusline.js) differs from the installed `claude --version` on that machine.
# Sessions that are working or blocked are skipped. For each restarted session: /exit (typed with
# `hc keys`), wait for the shell, read the `claude ... --resume <id>` line Claude prints on exit
# (it carries the original model/permission flags), and type it again with --name <tab name>.
# Prints one line: RESULT {"restarted":[...],"skipped":[...],"busy":false,"installed":"x.y.z"}
param([string]$Machine = '', [string]$Only = '', [switch]$DryRun, [switch]$Force)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$OutputEncoding = [Text.Encoding]::UTF8

$mutex = New-Object System.Threading.Mutex($false, 'Local\herdr-claude-restart')
if (-not $mutex.WaitOne(0)) { Write-Output 'RESULT {"busy":true}'; exit 0 }

try {
  $restarted = @(); $skipped = @(); $installed = ''

  function Get-Installed {
    if ($Machine) { $r = hc exec --on $Machine claude --version } else { $r = claude --version }
    if ("$r" -match '(\d+\.\d+\.\d+)') { return $Matches[1] }
    return ''
  }
  function Get-Term($addr) { hc get $addr --json | ConvertFrom-Json }
  function Model-Id($display) {
    if ($display -match '^(Opus|Sonnet|Haiku|Fable)\s+(\d+)\.(\d+)') { return "claude-$($Matches[1].ToLower())-$($Matches[2])-$($Matches[3])" }
    return ''
  }

  $installed = Get-Installed
  if (-not $installed) { throw "cannot read the installed claude version" }

  $ls = hc ls --json | ConvertFrom-Json
  $mine = @($ls.terminals | Where-Object {
    $_.agent -eq 'claude-code' -and ( ($Machine -and $_.address.StartsWith("$Machine/")) -or (-not $Machine -and -not $_.address.Contains('/')) )
  })

  foreach ($t in $mine) {
    $addr = $t.address
    $tab = if ($t.where -match ' / (.+)$') { $Matches[1] } else { $addr }
    if ($Only -and $tab -ne $Only) { continue }
    $info = Get-Term $addr
    $ver = $info.labels.'cc.ver'
    $state = $info.status.state
    if (-not $ver) { $skipped += "$tab (version unknown)"; continue }
    if ($ver -eq $installed -and -not $Force) { continue }                       # already current
    if ($state -notin 'idle','done') { $skipped += "$tab ($state)"; continue }
    if ($DryRun) { $restarted += "$tab (dry-run $ver -> $installed)"; continue }

    hc keys $addr '/' e x i t enter | Out-Null
    $gone = $false; $bg = $false
    for ($i = 0; $i -lt 45; $i++) {
      Start-Sleep -Seconds 1
      # /exit with background shell work (Monitor, watch loops) opens a "Background work is running" menu:
      # choose "Stay" (esc) and skip this session instead of killing its tasks.
      if ($i -ge 1 -and $i -le 6 -and ((hc read $addr --lines 15) -join "`n") -match 'Background work is running') {
        hc keys $addr esc | Out-Null; $bg = $true; break
      }
      $now = Get-Term $addr
      if ($now.state -ne 'live') { break }
      if (-not $now.status -or -not $now.status.app) { $gone = $true; break }
    }
    if ($bg) { $skipped += "$tab (background tasks running: stop them with TaskStop, then retry)"; continue }
    if (-not $gone) { $skipped += "$tab (did not exit)"; continue }

    # wait until the shell has drawn its prompt (typing earlier can be lost)
    for ($i = 0; $i -lt 15; $i++) {
      $tail = @((hc read $addr --lines 6) | Where-Object { $_ -match '\S' }) | Select-Object -Last 1
      if ("$tail" -match '^PS .*>\s*$') { break }
      Start-Sleep -Seconds 1
    }
    Start-Sleep -Milliseconds 700
    $screen = (hc read $addr --lines 40) -join "`n"
    # the screen may still hold older resume lines: take the last one
    $rm = [regex]::Matches($screen, '(?m)^\s*claude\s+(.*?)--resume\s+([0-9a-fA-F-]{36})')
    if ($rm.Count -eq 0) { $skipped += "$tab (no resume line)"; continue }
    $flags = $rm[$rm.Count - 1].Groups[1].Value.Trim(); $sid = $rm[$rm.Count - 1].Groups[2].Value
    if ($flags -notmatch '--model') {
      $m = Model-Id $info.labels.'cc.model'
      if ($m) { $flags = "--model $m $flags".Trim() }
    }
    $name = "'" + ($tab -replace "'", "''") + "'"
    $cmd = "claude $flags --resume $sid --name $name"
    hc send $addr $cmd | Out-Null
    $up = $false
    for ($i = 0; $i -lt 25; $i++) {
      Start-Sleep -Seconds 1
      $now = Get-Term $addr
      if ($now.status -and $now.status.app) { $up = $true; break }
    }
    if ($up) { $restarted += $tab } else { $skipped += "$tab (restarted but not confirmed: claude --resume $sid)" }
  }

  $res = @{ restarted = $restarted; skipped = $skipped; busy = $false; installed = $installed } | ConvertTo-Json -Compress -Depth 4
  Write-Output "RESULT $res"
}
finally { $mutex.ReleaseMutex() }
