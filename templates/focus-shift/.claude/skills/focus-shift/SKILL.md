---
name: focus-shift
description: Make sure a text input (text field, search box, chat composer, textarea, contenteditable) does not move when it gains focus, and test it. Use when adding or restyling an input or its placeholder or focus styles, when an input sits in a zoomed or scaled view, and when someone reports text, placeholder or caret jumping by a pixel or two on click.
---

# focus-shift

Every text input gets the focus-shift check: its text and frame may not move more than 0.4 pt (CSS px) between
unfocused empty, unfocused with text, focused with text and focused empty, at several zooms and sub-point
offsets. Causes, fixes and the check in full: `docs/methods/focus-shift.md`.

## When you add or restyle an input

1. Draw focus without changing the box: outline, box-shadow, border-color on a fixed-width border, or a ring
   outside layout. Keep the placeholder's font, size, line height and padding the same as the text's.
2. Add a test:
   - AppKit or SwiftUI on macOS: copy `scripts/focus-shift/FocusShiftCheck.swift` into the test target and call
     `FocusShiftCheck.run(size:text:make:)` with a `make` that builds the real input.
   - Web: `checkFocusShift(page, selector)` from `scripts/focus-shift/focus-shift.mjs` in a Playwright test, at
     each deviceScaleFactor the app ships to.
   - Android: the same four states and diff in a Compose screenshot test (method doc, Android section).
3. Web: run `node scripts/focus-shift/focus-css-lint.mjs <src>` and fix or accept each finding.
4. Put the report line (`focus-shift: ok (N samples)`) in the PR or the report.

## When an input jumps on click

- Run the check first; its failure lines name the state, zoom and offset, and whether the text moved, changed
  height, or the box changed.
- Box changed on web: a `:focus` rule changes border width, padding, height or font. The lint usually finds it.
- Text moved only at fractional zooms or offsets on macOS: the field editor's clip view is rounded to device
  pixels. Try `scripts/focus-shift/FieldEditorAlign.swift` and re-run the check, or keep the input at whole-point
  positions and integer scales.
- Text moved at every zoom: the placeholder and the text are drawn with different insets (a SwiftUI overlay,
  a custom cell or decoration box). Make one inset the source for both.
- Whole page moved on iPhone: an input with font-size under 16px; iOS Safari zooms on focus.
