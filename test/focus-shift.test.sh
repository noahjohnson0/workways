#!/usr/bin/env bash
# Tests for templates/focus-shift:
#   1. focus-css-lint.mjs flags exactly the expected lines in the fixtures and
#      passes the clean fixture.
#   2. focus-shift.mjs parses; when Playwright is available it runs against
#      fixtures/focus-shift/inputs.html in headless Chrome (good inputs pass,
#      bad ones fail). Set FOCUS_SHIFT_PLAYWRIGHT=<dir with node_modules> and
#      FOCUS_SHIFT_CHANNEL=chrome to use an installed Chrome; skipped otherwise.
#   3. On macOS with swiftc: builds FocusShiftCheck.swift + FieldEditorAlign.swift
#      in Swift 6 mode with a test main and runs it (a plain NSTextField passes at
#      zoom 1, a field with a 2 pt editing offset fails). Opens no visible window.
set -eu

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC="$ROOT/templates/focus-shift/scripts/focus-shift"
FIX="$ROOT/test/fixtures/focus-shift"
T=$(mktemp -d "${TMPDIR:-/tmp}/focus-shift-test.XXXXXX")
trap 'rm -rf "$T"' EXIT
FAIL=0
ok()  { echo "  ok    $*"; }
bad() { echo "  FAIL  $*"; FAIL=1; }

echo "focus-css-lint"
EXPECTED="bad.css:3: ios-zoom
bad.css:4: focus-box
bad.css:5: focus-box
bad.css:6: focus-box
bad.css:13: focus-box
bad.tsx:2: tw-focus-box
bad.tsx:3: tw-focus-box
bad.tsx:4: tw-focus-box
bad.tsx:4: tw-focus-box
nested.scss:3: focus-box
page.html:3: focus-box
page.html:5: tw-focus-box"
set +e
(cd "$FIX" && node "$SRC/focus-css-lint.mjs" bad.css bad.tsx nested.scss page.html) > "$T/lint.out"
code=$?
set -e
GOT=$(grep -E '^[a-z.]+:[0-9]+: ' "$T/lint.out" | sed -E 's/^([^:]+:[0-9]+: [a-z-]+):.*/\1/')
if [ "$GOT" = "$EXPECTED" ] && [ "$code" = 1 ]; then ok "flags the 12 expected lines, exit 1"
else bad "lint findings differ (exit $code):"; diff <(echo "$EXPECTED") <(echo "$GOT") || true; fi
if node "$SRC/focus-css-lint.mjs" "$FIX/good.css" > /dev/null; then ok "clean fixture passes"
else bad "clean fixture flagged"; fi

echo "focus-shift.mjs (web)"
if node --check "$SRC/focus-shift.mjs"; then ok "parses"; else bad "syntax error"; fi
set +e
node "$ROOT/test/focus-shift-web.test.mjs"
code=$?
set -e
case $code in
  0) ok "good inputs pass, bad inputs fail" ;;
  3) echo "  skip  no Playwright (set FOCUS_SHIFT_PLAYWRIGHT)" ;;
  *) bad "web check" ;;
esac

echo "FocusShiftCheck.swift (AppKit)"
if [ "$(uname)" = Darwin ] && command -v swiftc > /dev/null; then
  if swiftc -swift-version 6 -parse-as-library -O -o "$T/fs-appkit" \
       "$SRC/FocusShiftCheck.swift" "$SRC/FieldEditorAlign.swift" "$FIX/appkit-main.swift" 2> "$T/swiftc.err"; then
    ok "builds in Swift 6 mode"
    if "$T/fs-appkit" | sed 's/^/        /'; then ok "plain field passes at zoom 1, shifted field fails"
    else bad "AppKit check"; fi
  else
    bad "swiftc failed"; sed 's/^/        /' "$T/swiftc.err" | head -30
  fi
else
  echo "  skip  needs macOS and swiftc"
fi

[ "$FAIL" = 0 ] && echo "focus-shift: all passed" || echo "focus-shift: FAILED"
exit "$FAIL"
