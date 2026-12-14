#!/usr/bin/env python3
# Herdr Claude restore for macOS/Linux (the Windows twin is herdr-restore.ps1).
#   --mode snapshot : remember which Claude session each Herdr tab holds (space/tab -> session id).
#   --mode restore  : for tabs that are a bare shell (after a reboot), type `claude --resume <id>`.
#   --mode both     : restore, then snapshot (default).
# Only touches terminals of THIS computer that are not running an agent; skips sessions that are
# already running; a lock file stops two runs from overlapping.
# The map lives in ~/.config/herdr-app/data/claude-restore/map.json (extraArgs there is yours to edit).
import argparse, fcntl, json, os, shlex, subprocess, sys

ap = argparse.ArgumentParser()
ap.add_argument("--mode", default="both", choices=["snapshot", "restore", "both"])
mode = ap.parse_args().mode

HOME = os.path.expanduser("~")
D = os.path.join(HOME, ".config", "herdr-app", "data", "claude-restore")
os.makedirs(D, exist_ok=True)
MAP = os.path.join(D, "map.json")

lock = open(os.path.join(D, "restore.lock"), "w")
try:
    fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
except OSError:
    print('RESULT {"busy":true}'); sys.exit(0)


def run(*a):
    r = subprocess.run(list(a), capture_output=True, text=True, encoding="utf-8")
    return r.stdout


def jget(*a, default=None):
    try:
        return json.loads(run(*a))
    except Exception:
        return default


m = {}
if os.path.exists(MAP):
    try:
        m = json.load(open(MAP, encoding="utf-8"))
    except Exception:
        m = {}


def running():
    lst = jget("claude", "agents", "--json", default=[]) or []
    return lst, {s["sessionId"] for s in lst if s.get("sessionId")}


def tabs():
    ls = jget("hc", "ls", "--json", default={}) or {}
    for t in ls.get("terminals", []):
        if "/" in t.get("address", ""):  # a terminal of another machine
            continue
        yield t


def ancestors(pid):
    out = set()
    while pid and pid > 1 and pid not in out:
        out.add(pid)
        try:
            pid = int(run("ps", "-o", "ppid=", "-p", str(pid)).strip() or 0)
        except ValueError:
            break
    return out


def tab_name(t):
    w = t.get("where") or ""
    return w.split(" / ", 1)[1] if " / " in w else t["address"]


resumed, skipped, saved = [], [], 0

if mode in ("restore", "both"):
    lst, ids = running()
    for t in tabs():
        key = t.get("where", "").replace(" / ", "/")
        if key not in m or t.get("agent"):
            continue
        e = m[key]
        if e["sessionId"] in ids:
            skipped.append(key + " (already running)"); continue
        now = jget("hc", "get", t["address"], "--json", default={}) or {}
        if now.get("state") != "live" or now.get("reported") or (now.get("status") or {}).get("app"):
            continue
        if e["sessionId"] in running()[1]:
            skipped.append(key + " (already running)"); continue
        extra = (" " + e["extraArgs"]) if e.get("extraArgs") else ""
        cmd = "cd %s && claude --resume %s --name %s%s" % (
            shlex.quote(e["cwd"]), e["sessionId"], shlex.quote(e["name"]), extra)
        run("hc", "send", t["address"], cmd)
        resumed.append(key)

if mode in ("snapshot", "both"):
    lst, ids = running()
    for t in tabs():
        if t.get("agent") != "claude-code":
            continue
        info = jget("hc", "get", t["address"], "--json", default={}) or {}
        cwd, name = info.get("cwd"), tab_name(t)
        # the session whose process sits under this terminal's shell (works for any tab/session name)
        tpids = {info.get("pid"), (info.get("foreground") or {}).get("pid")} - {None}
        hit = next((s for s in lst if tpids & ancestors(s.get("pid"))), None)
        if not hit:
            same = [s for s in lst if s.get("cwd") == cwd]
            hit = next((s for s in same if s.get("name") == name), None)
        if not hit:
            continue
        key = t["where"].replace(" / ", "/")
        old = m.get(key, {})
        m[key] = {"sessionId": hit["sessionId"], "cwd": hit.get("cwd") or cwd, "name": hit.get("name") or name,
                  "extraArgs": old.get("extraArgs")}
        saved += 1
    json.dump(m, open(MAP, "w", encoding="utf-8"), ensure_ascii=False, indent=2)

print("RESULT " + json.dumps({"resumed": resumed, "skipped": skipped, "saved": saved}, ensure_ascii=False))
