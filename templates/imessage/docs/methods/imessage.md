# iMessage from an agent

How an agent on a Mac sends and reads iMessages, and the gotchas behind `scripts/imessage/`.

## Sending

`send.sh` drives Messages with AppleScript: `send <text> to participant <handle> of (1st account whose service type
= iMessage)`. The text goes in as an `osascript` argument read from a file, so quotes, newlines and Unicode spaces
survive. `--file` sends a file by `POSIX file`, which needs an absolute path.

- The first run asks for Automation permission (terminal controls Messages). On a headless or remote Mac that prompt
  hangs the script with no output: grant it once at the console.
- AppleScript can send text and files only. No tapbacks, reactions, edits, unsends or effects.
- Group chats need `text chat id "..."`; sending to one participant opens a separate one-to-one chat.

## Links

A link sent with AppleScript shows only a bare link bubble: the domain and a Safari compass icon, with no title or
image. In `chat.db` the row has no `com.apple.messages.URLBalloonProvider` balloon and a null `payload_data`,
while the same link pasted into Messages by hand gets the balloon and a payload, and with it the full card
(measured on macOS, 2026-12). The page's Open Graph tags don't matter here. For a link that should show a card,
give the user the URL to paste. To check a page's own card, see the `link-previews` cluster.

## Reading

`read.sh` opens `~/Library/Messages/chat.db` read-only (`mode=ro`) and joins `message` to `handle` on the last 10
digits of the number (or the full email). Newer messages leave `text` null and keep the body in `attributedBody`, a
typedstream blob: the NSString payload follows the bytes `NSString`, 5 bytes of header, then a length (one byte,
or `0x81` + 2 little-endian bytes, or `0x82` + 4). Dates are nanoseconds since 2001-01-01.

The terminal needs Full Disk Access to open `chat.db`. Without it the error is a plain "unable to open database";
report it instead of retrying.

## ASCII art

Bubbles use SF, which is proportional: 17 pt on iPhone, 13 pt on Mac (`defaults read com.apple.MobileSMS`
shows `BalloonTextFontSize = 13`). A space is about 4.4 pt while `W` is about 14 pt, so monospace columns drift.

`fit.swift` re-spaces the art with mixed-width Unicode spaces (em, en, figure, three-per-em, normal, medium math,
four-per-em, narrow no-break, punctuation, six-per-em, thin, hair). They add up with no kerning, so every token can
start exactly at `column * cell`.

- Widths don't scale linearly between 17 and 13 pt (the hair space is 0.76 pt vs 0.84 pt), so each size gets its
  own cell width and each gap picks the combination that minimizes the worse error of the two. Fitting one size
  alone leaves 4-8 px of drift at the other.
- Tokens: words (text with single spaces) keep their natural width. Art glyphs (`/ \ ( ) o ^`) sit centred in
  their own cell. Runs of `|` are bars. Rules (3+ `-`, `_`, `=` or `.`) are redrawn to the slot length, rounded
  down at both sizes so the next token is never overrun.
- The last token on the widest lines is right-aligned to the grid edge, so `|` and `.` corners line up.
- The cell is the widest character in use. Capitals, `#` and symbols like `★` widen every column, so lowercase art
  fits more columns.

### Width

An iPhone bubble wraps lines wider than about 265 pt at 17 pt (an estimate for a 393 pt wide phone). With
lowercase text that is roughly 18-22 columns; `fit.swift` prints `WARN` past it. Wrapped lines wreck the art.

### Limits

Alignment holds for SF only: Android/RCS recipients or a custom text size see drift. If alignment matters more than
it being text, render a PNG and send the file:

```
magick -background '#0b0b0d' -fill white -font /System/Library/Fonts/Menlo.ttc -pointsize 28 label:@art.txt art.png
scripts/imessage/send.sh <to> --file "$PWD/art.png"
```
