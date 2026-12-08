#!/usr/bin/env bash
# Save a secret to the keychain behind Touch ID. The user pastes it into a hidden macOS pop-up
# (an agent runs this itself: the dialog appears on the user's screen, and agent shells have no
# stdin for `read -s`), then it is read back once to prove the Touch ID gate works.
# The value goes dialog -> pipe -> keychain: never echoed, logged, in argv, or in a file.
# Usage: bash scripts/tpkc/store.sh <service> <account> ["what to paste"]
# Exit: 0 stored, 1 cancelled or empty.
set -euo pipefail
cd "$(dirname "$0")"
SERVICE=${1:?service}; ACCOUNT=${2:?account}; LABEL=${3:-"Secret for $SERVICE / $ACCOUNT"}

# The AppleScript lives in a function, not in a heredoc inside $(...): macOS /bin/bash 3.2
# fails to parse parentheses in a heredoc inside command substitution. Text goes in as argv,
# never interpolated into the script, so quotes in a label can't break or inject AppleScript.
ask_dialog() { # <prompt> <title>
  osascript - "$1" "$2" 2>/dev/null <<'OSA'
on run argv
  set r to display dialog (item 1 of argv) default answer "" with hidden answer ¬
    with title (item 2 of argv) buttons {"Cancel", "Store"} default button "Store" cancel button "Cancel"
  return text returned of r
end run
OSA
}

PW=$(ask_dialog "$LABEL" "Store in keychain: $SERVICE") || { echo "cancelled: nothing stored"; exit 1; }
[ -n "$PW" ] || { echo "nothing entered: nothing stored"; exit 1; }
printf '%s' "$PW" | ./tpkc store "$SERVICE" "$ACCOUNT"
unset PW
echo "verifying (Touch ID prompt incoming)..."
./tpkc get "$SERVICE" "$ACCOUNT" "verify $SERVICE" | wc -c | xargs -I{} echo "read back {} bytes"
