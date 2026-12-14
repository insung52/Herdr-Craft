# Herdr Claude restore.
#   -Mode snapshot : remember which Claude session each Herdr tab holds (tab name -> session id).
#   -Mode restore  : for tabs that are a bare shell (after a reboot), type `claude --resume <id>`.
#   -Mode both     : restore, then snapshot (default).
#
# Safe to run any time and more than once:
#  - only touches terminals that are NOT running an agent,
#  - skips sessions that are already running anywhere,
#  - a named mutex stops two runs from overlapping.
# The map lives in ~/.config/herdr-app/data/claude-restore/map.json (extraArgs there is yours to edit).
param([ValidateSet('snapshot','restore','both')][string]$Mode = 'both')

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$OutputEncoding = [Text.Encoding]::UTF8

$mutex = New-Object System.Threading.Mutex($false, 'Local\herdr-claude-restore')
if (-not $mutex.WaitOne(0)) { Write-Output 'RESULT {"busy":true}'; exit 0 }

try {
  $dir = Join-Path $env:USERPROFILE '.config\herdr-app\data\claude-restore'
  New-Item -ItemType Directory -Force -Path $dir | Out-Null
  $mapFile = Join-Path $dir 'map.json'

  $map = @{}
  if (Test-Path $mapFile) {
    $obj = Get-Content $mapFile -Raw -Encoding UTF8 | ConvertFrom-Json
    foreach ($p in $obj.PSObject.Properties) {
      $e = @{}; foreach ($q in $p.Value.PSObject.Properties) { $e[$q.Name] = $q.Value }
      $map[$p.Name] = $e
    }
  }

  function Get-Running {
    # every running session (background + interactive), by session id
    $set = @{}; $list = @()
    try { $list = @(claude agents --json | ConvertFrom-Json) } catch {}
    foreach ($s in $list) { if ($s.sessionId) { $set[$s.sessionId] = $s } }
    return @{ set = $set; list = $list }
  }

  function Get-Tabs {
    $ls = herdr-app ls | ConvertFrom-Json
    foreach ($sp in $ls.spaces) { foreach ($t in $sp.tabs) {
      [pscustomobject]@{ space = $sp.name; tab = $t.name; terminals = @($t.terminals) }
    } }
  }

  $resumed = @(); $skipped = @(); $saved = 0

  if ($Mode -in 'restore','both') {
    $run = Get-Running
    foreach ($t in Get-Tabs) {
      $key = "$($t.space)/$($t.tab)"
      if (-not $map.ContainsKey($key)) { continue }
      $term = $t.terminals | Select-Object -First 1
      if (-not $term) { continue }
      if ($term.app) { continue }                       # an agent is already running here
      $e = $map[$key]
      if ($run.set.ContainsKey($e.sessionId)) { $skipped += "$key (already running)"; continue }

      # look again right before typing (it may have just started)
      $now = hc get $term.terminal --json | ConvertFrom-Json
      if ($now.state -ne 'live' -or $now.reported -or $now.status.app) { continue }
      if ((Get-Running).set.ContainsKey($e.sessionId)) { $skipped += "$key (already running)"; continue }

      $q = { param($s) "'" + ($s -replace "'", "''") + "'" }
      $extra = if ($e.extraArgs) { " $($e.extraArgs)" } else { '' }
      $cmd = "Set-Location -LiteralPath $(& $q $e.cwd); claude --resume $($e.sessionId) --name $(& $q $e.name)$extra"
      hc send $term.terminal $cmd | Out-Null
      $resumed += $key
    }
  }

  if ($Mode -in 'snapshot','both') {
    $run = Get-Running
    foreach ($t in Get-Tabs) {
      $term = $t.terminals | Select-Object -First 1
      if (-not $term -or $term.app -ne 'claude-code') { continue }
      $info = hc get $term.terminal --json | ConvertFrom-Json
      # the session whose --name equals the tab name, started in this terminal's folder
      $hit = $run.list | Where-Object { $_.name -eq $t.tab -and $_.cwd -eq $info.cwd } | Select-Object -First 1
      if (-not $hit) { continue }
      $key = "$($t.space)/$($t.tab)"
      $old = if ($map.ContainsKey($key)) { $map[$key] } else { @{} }
      $map[$key] = @{ sessionId = $hit.sessionId; cwd = $info.cwd; name = $t.tab; extraArgs = $old.extraArgs }
      $saved++
    }
    $map | ConvertTo-Json -Depth 5 | Set-Content -Path $mapFile -Encoding UTF8
  }

  $res = @{ resumed = $resumed; skipped = $skipped; saved = $saved } | ConvertTo-Json -Compress -Depth 4
  Write-Output "RESULT $res"
}
finally { $mutex.ReleaseMutex() }
