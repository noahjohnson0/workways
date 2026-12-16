#!/usr/bin/env bash
# waiter-sweep.sh: find orphaned "wait for X" shell loops left behind by agents.
#
# An agent waits on a job with `until <check>; do sleep N; done` (often over ssh on a
# compute host). When the agent dies or its session closes, nothing ends the loop.
# This lists shells whose command line holds such a loop, with:
#   - age
#   - SELF: a `pgrep -f PAT` whose PAT matches a waiter loop's own command line (its
#     own on Linux; on macOS, which skips ancestors, a second loop with the same
#     pattern), so "the job is still running" stays true and the loop never ends
#   - STALE: every log/file the loop names is missing or untouched for over --stale minutes
#   - no deadline: no `timeout`, deadline or attempt counter in the loop
#
# Dry run by default; --kill sends SIGTERM to the flagged loops (SELF or STALE, and
# older than --min). Hosts: local by default, or ssh hosts given with --host (repeatable).
# `while true` keep-alive loops are supervisors, not waiters, and are skipped.
# Needs python3 on the machine running this script; remote hosts need only ps and stat.
set -euo pipefail

usage() {
  cat <<'USAGE'
usage: waiter-sweep.sh [options]
  --host H     check host H over ssh (repeatable; "local" for this machine; default local)
  --min M      only loops older than M minutes (default 60)
  --stale M    a named file untouched this long counts as stale (default 60)
  --kill       SIGTERM flagged loops (SELF or STALE) instead of only listing them
  -h, --help   this text
USAGE
}

hosts=() min=60 stale=60 kill=0
while [ $# -gt 0 ]; do
  case "$1" in
    --host) hosts+=("$2"); shift 2 ;;
    --min) min="$2"; shift 2 ;;
    --stale) stale="$2"; shift 2 ;;
    --kill) kill=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "unknown option: $1" >&2; usage >&2; exit 2 ;;
  esac
done
[ ${#hosts[@]} -eq 0 ] && hosts=(local)

run() {   # run a command on a host
  local h="$1"; shift
  if [ "$h" = local ]; then bash -c "$*"; else ssh -o BatchMode=yes -o ConnectTimeout=8 "$h" "$*"; fi
}

for h in "${hosts[@]}"; do
  ps_out=$(run "$h" 'uname; ps -Ao pid=,etime=,command=') || { echo "$h: unreachable" >&2; continue; }
  # first pass: pick loops and the files they name
  plan=$(printf '%s\n' "$ps_out" | MIN="$min" python3 -c '
import os, re, shlex, sys
min_s = int(os.environ["MIN"]) * 60
def secs(e):
    d, _, t = e.rpartition("-")
    p = [int(x) for x in t.split(":")]
    while len(p) < 3: p.insert(0, 0)
    return (int(d) if d else 0) * 86400 + p[0] * 3600 + p[1] * 60 + p[2]
os_name = sys.stdin.readline().strip()
loops = []
for line in sys.stdin:
    parts = line.split(None, 2)
    if len(parts) < 3: continue
    pid, et, cmd = parts
    cmd = cmd.strip()
    if not re.search(r"\b(until|while)\b.*\bsleep\b", cmd): continue
    if not re.match(r"\S*(ba|z|da)?sh\s+-c\b", cmd): continue      # the shell, not its children
    if "waiter-sweep" in cmd: continue
    if re.search(r"\bwhile\s+(true|:)\s*;", cmd): continue        # a supervisor (keep-alive), not a waiter
    loops.append((pid, secs(et), cmd))
for pid, age, cmd in loops:
    if age < min_s: continue
    flags = []
    for pat in re.findall(r"pgrep\s+(?:-\w+\s+)*?-\w*f\w*\s+(\"[^\"]+\"|\x27[^\x27]+\x27|\S+)", cmd):
        pat = pat.strip("\"\x27")
        try:
            # Linux pgrep skips only itself, so the loop shell itself matches; macOS pgrep
            # skips its ancestors, but a second loop with the same pattern still matches
            if any(re.search(pat, c) for p2, _, c in loops if p2 != pid or os_name != "Darwin"): flags.append("SELF")
        except re.error:
            pass
    if not re.search(r"\btimeout\b|deadline|\$SECONDS|attempt|tries|\bn=\$\(\(", cmd):
        flags.append("no-deadline")
    files = set()
    for var, val in re.findall(r"\b([A-Za-z_]\w*)=(\S+?)(?:;|\s)", cmd):
        if "/" in val: files.add(val)
    files |= set(re.findall(r"(?:~|/)[\w./-]+\.(?:log|txt|json|out|err|done|status)\b", cmd))
    print(pid, age, ",".join(sorted(set(flags))) or "-", " ".join(sorted(files)) or "-", cmd[:200].replace("\t", " "), sep="\t")
')
  [ -z "$plan" ] && { echo "$h: no waiter loops older than ${min} min"; continue; }
  while IFS=$'\t' read -r pid age flags files cmd; do
    st=""
    if [ "$files" != "-" ]; then
      # mtime of each named file, 0 if it does not exist, then the host's clock
      read -r -a t <<< "$(run "$h" "for f in $files; do stat -f %m \"\$f\" 2>/dev/null || stat -c %Y \"\$f\" 2>/dev/null || echo 0; done | sort -n | tail -1; date +%s" | tr '\n' ' ')"
      if [ "${#t[@]}" -ge 2 ]; then
        if [ "${t[0]}" = 0 ]; then st=" files=missing"; idle=$stale
        else idle=$(( (t[1] - t[0]) / 60 )); st=" files_idle=${idle}m"; fi
        if [ "$idle" -ge "$stale" ]; then
          if [ "$flags" = - ]; then flags=STALE; else flags="$flags,STALE"; fi
        fi
      fi
    fi
    printf '%s pid=%s age=%sh flags=%s%s\n    %s\n' "$h" "$pid" "$(( age / 3600 ))" "$flags" "$st" "$cmd"
    if [ "$kill" = 1 ] && [[ "$flags" == *SELF* || "$flags" == *STALE* ]]; then
      run "$h" "kill $pid" && echo "    killed"
    fi
  done <<< "$plan"
done
