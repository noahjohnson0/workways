# Focus shift: text inputs must not move when focused

Clicking into a text input must not move anything. The placeholder, the typed text, the caret and the field's
frame stay where they were before the click, to within a fraction of a point. A move of 1 to 3 px on focus is a
common bug in chat composers, search fields and form inputs, and it is easy to miss in review because it only
shows during the click. Every text input gets the focus-shift check below.

## 1. The bug

When the input gains focus, one or more of these happens:

- the placeholder or text jumps up or down by 1 to 3 px, sometimes sideways;
- the field grows or shrinks by a pixel or two, pushing the content below it;
- on an empty field, the placeholder moves when the caret appears, then moves back when the first character
  replaces it.

It often shows only at some zoom levels, scales or window positions, so a field that looks right at 100% on one
display jumps on another.

## 2. Causes, by platform

### AppKit (NSTextField, NSSearchField)

An unfocused NSTextField draws its own text through its cell. While it has focus, the text is drawn by a separate
object: the window's field editor, an NSTextView that AppKit puts inside an NSClipView it adds to the field. AppKit
places that clip view's frame and scroll position on whole device pixels. When the field sits at a fractional
position, or is drawn at a scale that is not a whole number (a magnified NSScrollView, a zoomed canvas, a
container whose bounds are scaled), the rounding puts the editor's text 0.5 to 2.5 pt away from where the cell drew
it. Measured with `scripts/focus-shift/FocusShiftCheck.swift` on a plain bezeled NSTextField: no move at zoom 1,
0.5 to 0.75 pt at zoom 1.25 and 2/3 with sub-point offsets.

Fix: while all the text fits, scroll the field editor's clip view so the editor's origin lands on the cell's text
origin (`cell.titleRect(forBounds:)`), and redo it whenever the clip view's bounds or the editor's frame change.
`scripts/focus-shift/FieldEditorAlign.swift` does this. It removed the jump in the app it came from (SwiftUI and
AppKit fields in a zoomed chat view and a magnified canvas). In this repo's test it did not help a bezeled
NSTextField in a bounds-scaled container, because the text baseline is also snapped when drawn. Apply it, then run
the check on your fields. Keeping inputs at whole-point positions and integer scales avoids the rounding in the
first place.

Other AppKit causes:

- A custom NSTextFieldCell that overrides `drawingRect(forBounds:)` or `titleRect(forBounds:)` for drawing but
  not `select(withFrame:...)` and `edit(withFrame:...)`, or the other way round. The editor then gets a different
  rect from the one the text was drawn in.
- An NSTextView composer whose `textContainerInset` or `lineFragmentPadding` is changed in
  `becomeFirstResponder`, or a placeholder drawn in `draw(_:)` at an origin that does not match the text
  container's.
- A focus ring drawn by changing the bezel or border width.

### SwiftUI

- The placeholder is a `Text` overlaid on a `TextField` or `TextEditor`, with different padding, font, or line
  height from the editor. On macOS `TextEditor` insets its text by the NSTextView's `lineFragmentPadding` (5 pt by default) and
  any `textContainerInset`; an overlay `Text` with `.padding(8)` does not land on the same baseline.
- The overlay is shown with `if text.isEmpty`, and the view's height changes when it is removed.
- A focus border drawn with `.overlay(RoundedRectangle().stroke(lineWidth: focused ? 2 : 1))` inside a frame that
  sizes to content, or `.padding(focused ? 7 : 8)` to compensate for a thicker stroke. Draw the focus border with
  `strokeBorder` on a fixed frame, or as an outer ring that does not take layout space.
- On macOS, SwiftUI's `TextField` is an NSTextField underneath, so the AppKit field editor rounding above applies
  inside `.scaleEffect` and magnified scroll views.

### Web (CSS)

- `:focus` or `:focus-visible` changes `border-width`, `padding`, `margin`, `height`, `line-height` or `font-size`.
  Draw focus with `outline` (and `outline-offset`), `box-shadow`, or `border-color` alone. None of these change the
  box.
- A `transition` on border or padding makes the move animate, so it shows as a slide.
- `::placeholder` with a different `font-size` or `line-height` from the value. Chrome and Safari place the
  placeholder in the same line box, but a smaller font sits on a different baseline.
- iOS Safari zooms the page when an input with `font-size` under 16px gains focus. Everything moves. Use 16px or
  more on inputs for mobile.
- A contenteditable composer with a `::before` placeholder (`:empty::before { content: attr(data-placeholder) }`)
  whose `display`, `line-height` or `padding` differ from the text's. A cleared contenteditable can keep a `<br>`,
  so `:empty` stops matching and the placeholder disappears or moves.
- `<input>` and `contenteditable` lay out text differently: an input centers its single line vertically in its
  content box, a contenteditable starts at the top. Swapping one for the other on focus moves the text.

### Android (Compose and Views)

- Material `TextField` and `OutlinedTextField` animate the label from the placeholder position to the top border on
  focus. That is intended, but a `placeholder` slot and a `label` slot together, or a custom `decorationBox`,
  can move the text or change the field height on focus.
- A `decorationBox` or `OutlinedTextFieldDefaults.DecorationBox` with `contentPadding` that depends on the focus
  state, or a border width that changes on focus (`focusedBorderThickness` different from
  `unfocusedBorderThickness`) inside a field without a fixed height.
- `EditText` with a focused background drawable whose padding differs from the unfocused one: a drawable's
  padding becomes the view's padding.

## 3. The check

The check is the reusable part. For each text input:

1. Render it in four states:
   - **placeholder**: unfocused, empty;
   - **text**: unfocused, with text;
   - **focused text**: focused, with text;
   - **focused empty**: focused, empty.

   Type the placeholder's own words as the text, so the placeholder state and the text states draw the same glyphs
   and compare like for like.
2. Hide the caret and collapse the selection to the end of the text, so neither is counted as text.
3. Find the text's pixels. Render each state twice, once as styled and once with the text and placeholder colors
   set to transparent, and diff. Borders, outlines, focus rings and backgrounds are identical in both and drop out.
   From the diff take the ink's edges (rows and columns with a large difference) and its centroid (the mean pixel
   position weighted by how much each pixel changed).
4. Compare each state with the placeholder state:
   - the centroid must not move more than the tolerance vertically or horizontally;
   - the ink height must not change by more than the tolerance plus one capture pixel at each edge (catches a
     font-size or line-height change);
   - the field's frame (and its container's, for a composer that grows) must not move or resize by more than the
     tolerance.
5. Repeat at several zooms or scales and at sub-point offsets. Most of these bugs only show at fractional positions.
   Use zooms such as 0.75, 1, 1.25, 1.5 and 2/3, offsets such as (0, 0), (0.25, 0.375) and (0.5, 0.5), and each
   device scale the app ships to (1x, 2x, 3x).

Tolerance: 0.4 pt (or CSS px) by default. Compare centroids, not edges, for movement: a thresholded edge snaps to
the capture's pixel grid and flips by a whole pixel when antialiasing changes, while the centroid moves with the
text. Glyph rasterization at fractional positions still snaps baselines to device pixels, so a move of one device
pixel (0.5 pt at 2x) can be the renderer and not the layout. Moves of 1 pt or more are bugs.

### AppKit: `scripts/focus-shift/FocusShiftCheck.swift`

Copy it into a test target. It hosts the input in an offscreen borderless window (never ordered front, so no window
appears), inside a container whose bounds are scaled for each zoom, renders with `cacheDisplay(in:to:)` at 4 pixels
per point, and diffs as above.

```swift
import XCTest
import AppKit

@MainActor final class ComposerFocusShiftTests: XCTestCase {
    func testComposerDoesNotMoveOnFocus() {
        let result = FocusShiftCheck.run(size: NSSize(width: 320, height: 28),
                                         text: "Message the agent") { placeholder, ink in
            let field = ComposerField()          // the real input, styled as the app styles it
            field.textColor = ink
            field.placeholderAttributedString = NSAttributedString(string: placeholder,
                attributes: [.foregroundColor: ink, .font: field.font!])
            return field
        }
        XCTAssert(result.failures.isEmpty, result.report)
    }
}
```

The `make` closure builds a fresh input each time and draws its text and placeholder in the `ink` color it is
given (the check passes a real color, then `.clear`). For an input that is not an NSTextField, pass a `focus`
closure that makes the right subview first responder; for an NSTextView-based composer the check finds the text
view, sets its string, and hides its caret. For a SwiftUI field, host the view in an `NSHostingView` from `make`
and drive the text through its binding.

swift-testing works the same way: `#expect(result.failures.isEmpty, Comment(rawValue: result.report))`.

### Web: `scripts/focus-shift/focus-shift.mjs` (Playwright)

```js
import { test, expect } from '@playwright/test';
import { checkFocusShift } from '../scripts/focus-shift/focus-shift.mjs';

for (const deviceScaleFactor of [1, 2, 3]) {
  test.describe(`dpr ${deviceScaleFactor}`, () => {
    test.use({ deviceScaleFactor });
    test('composer does not move on focus', async ({ page }) => {
      await page.goto('/chat');
      const r = await checkFocusShift(page, '#composer');
      expect(r.failures, r.report).toEqual([]);
    });
  });
}
```

For each zoom and offset it applies `translate() scale()` to the input's parent (or `opts.frame`), sets each state
with `fill`, `blur` and a real `click`, takes two clipped screenshots per state (with `animations: 'disabled'`, so
focus transitions are measured at their end), injects CSS that makes the text, placeholder, `::before` and
`::after` transparent for the second one, and decodes both PNGs in the page with `createImageBitmap`. No
dependencies beyond Playwright. Options: `text`, `zooms`, `offsets`, `tolerance`, `frame`, `focusBy`
(`'click'` or `'focus'`), `margin`. The default matrix (4 zooms, 3 offsets, 4 states) takes 20 to 40 s per input;
narrow `zooms` and `offsets` in a fast suite and keep the full matrix in a nightly one.

The mouse is moved off the input after each click so `:hover` styles do not mix into the focused states. Check
hover separately if the input has hover styles that touch the box.

### Web: `scripts/focus-shift/focus-css-lint.mjs`

A dependency-free lint for the CSS causes, quick enough for pre-commit:

```bash
node scripts/focus-shift/focus-css-lint.mjs src/         # exits 1 on findings
```

- `focus-box`: a `:focus`, `:focus-visible` or `:focus-within` rule on the element itself sets border width,
  padding, margin, height, line-height, font, transform, position or similar. Skipped when the same selector
  without the pseudo-class in the same file sets the same value, or for border shorthands the same width.
- `ios-zoom`: a rule on `input`, `textarea`, `select` or `[contenteditable]` sets `font-size` under 16px.
- `tw-focus-box`: Tailwind `focus:`, `focus-visible:`, `focus-within:` (and `group-`/`peer-`) variants of box
  utilities such as `focus:border-2`, `focus:p-3`, `focus:h-10`, `focus:leading-6`, `focus:text-lg`,
  `focus:scale-105`. Color utilities (`focus:border-blue-500`, `focus:ring-2`) pass.

It reads `.css`, `.scss`, `.less`, `<style>` blocks and class attributes in `.html`, `.vue`, `.svelte` and
`.astro`, and class strings in JS and TS files. `focus-shift-ok` in a comment on the line accepts a finding. The
lint cannot see a base rule in another file, inline styles, UA defaults or computed layout, so it supplements the
rendered check and does not replace it.

### Android

The same four states and the same diff work in a Compose screenshot test (Roborazzi or Paparazzi): render the
field with `textStyle.color` and the placeholder color set to the real color, then to `Color.Transparent`, request
focus with a `FocusRequester` for the focused states, and compare ink centroids and the field's bounds from
`onGloballyPositioned`. Run it at font scale 1.0 and 1.3 and at more than one density.

## 4. AGENTS.md block

Paste into the repo's `AGENTS.md`:

```markdown
### Text inputs: focus shift

- Every text input gets the focus-shift check: rendered unfocused empty, unfocused with text, focused with
  text, focused empty, at several zooms/scales and sub-point offsets, its text and frame may not move more
  than 0.4 pt (CSS px). See `docs/methods/focus-shift.md`.
- New or restyled inputs add a test with `scripts/focus-shift/FocusShiftCheck.swift` (AppKit/SwiftUI on
  macOS) or `scripts/focus-shift/focus-shift.mjs` (web, Playwright). Paste the report line in the PR.
- Draw focus with outline, box-shadow, a fixed-width border's color, or a ring outside layout. Never change
  border width, padding, height, line-height or font-size on focus. Inputs on mobile web use 16px or larger.
- `node scripts/focus-shift/focus-css-lint.mjs <src>` runs in pre-commit for web code.
```
