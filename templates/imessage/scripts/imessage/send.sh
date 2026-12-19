#!/usr/bin/env bash
# send.sh <phone|email> <textfile>         send a file's text as one iMessage
# send.sh <phone|email> --file <abs path>  send a file (image, pdf, ...)
set -euo pipefail
usage() { echo "usage: send.sh <phone|email> <textfile> | send.sh <phone|email> --file <abs path>" >&2; exit 1; }
[ $# -ge 2 ] || usage
to=$1
if [ "$2" = "--file" ]; then
  [ $# -eq 3 ] || usage
  f=$(cd "$(dirname "$3")" && pwd)/$(basename "$3")
  [ -f "$f" ] || { echo "no such file: $f" >&2; exit 1; }
  osascript - "$to" "$f" <<'OSA'
on run argv
  tell application "Messages"
    set svc to 1st account whose service type = iMessage
    send (POSIX file (item 2 of argv)) to participant (item 1 of argv) of svc
  end tell
end run
OSA
else
  [ $# -eq 2 ] || usage
  osascript - "$to" "$(cat "$2")" <<'OSA'
on run argv
  tell application "Messages"
    set svc to 1st account whose service type = iMessage
    send (item 2 of argv) to participant (item 1 of argv) of svc
  end tell
end run
OSA
fi
echo "sent to $to"
