#!/usr/bin/env bash
# read.sh <phone digits or email> [n]: last n iMessages with that handle, oldest first, from chat.db (read-only).
set -euo pipefail
[ $# -ge 1 ] || { echo "usage: read.sh <phone digits|email> [n]" >&2; exit 1; }
exec python3 -I - "$1" "${2:-12}" <<'PY'
import sqlite3, sys, os, re
who, n = sys.argv[1], int(sys.argv[2])
key = re.sub(r"\D", "", who)[-10:] if "@" not in who else who
db = sqlite3.connect("file:" + os.path.expanduser("~/Library/Messages/chat.db") + "?mode=ro", uri=True)
rows = db.execute("""select datetime(m.date/1000000000+978307200,'unixepoch','localtime'), m.is_from_me, m.text,
  m.attributedBody, m.balloon_bundle_id from message m join handle h on m.handle_id=h.rowid
  where h.id like ? order by m.date desc limit ?""", (f"%{key}%", n)).fetchall()
def body(blob):
    # typedstream: the NSString payload follows b"NSString" then 5 bytes, then a length (1 byte, or 0x81 + 2 LE bytes)
    if not blob: return ""
    i = blob.find(b"NSString")
    if i < 0: return ""
    p = i + len(b"NSString") + 5
    ln = blob[p]
    if ln == 0x81: ln = int.from_bytes(blob[p+1:p+3], "little"); p += 3
    elif ln == 0x82: ln = int.from_bytes(blob[p+1:p+5], "little"); p += 5
    else: p += 1
    return blob[p:p+ln].decode("utf-8", "replace")
for ts, me, text, ab, balloon in reversed(rows):
    t = text or body(ab) or (f"[{balloon}]" if balloon else "[attachment or empty]")
    print(f"{ts} {'me  ' if me else 'them'} | {t}")
PY
