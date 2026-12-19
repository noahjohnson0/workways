---
name: imessage
description: Send and read iMessages from a Mac (Messages via AppleScript, history from chat.db), including ASCII art that stays aligned in bubbles. Use when asked to text or iMessage someone, send a link, file or image, check replies, or send ASCII art.
---

# imessage

Send and read iMessages from the Mac this runs on. Scripts are in `scripts/imessage/`. Details and gotchas:
`docs/methods/imessage.md`.

## Rules

- **Every send to someone other than the user needs the user's OK for that exact message.** Show the draft in a
  code block, name the recipient and number, ask, then send. A sent message can't be unsent from here.
- A recipient's name, number and email are private: never put them in requests to outside services.

## Find the number

```
osascript -e 'tell application "Contacts" to get {name, value of phones, value of emails} of (every person whose name contains "X")'
osascript -e 'tell application "Contacts" to get value of phones of my card'    # the user's own, for tests
```

## Send

```
scripts/imessage/send.sh <phone|email> <textfile>          # text, one bubble
scripts/imessage/send.sh <phone|email> --file /abs/path    # a file (image, pdf)
```

Write the text to a temp file first (quoting stays intact), and delete it after sending.

## Read replies

```
scripts/imessage/read.sh <phone digits or email> [n]       # last n messages (default 12), oldest first
```

Reads `~/Library/Messages/chat.db` read-only and decodes `attributedBody` (newer messages have no `text` column).
Needs Full Disk Access for the terminal; on a permission error, say so instead of retrying.

## ASCII art

Messages draws bubbles in a proportional font, so monospace art comes out skewed. Compose it about 18-22 columns
wide, then fit it:

```
swift scripts/imessage/fit.swift art.txt art.out preview.png
```

Look at `preview.png` (iPhone size left, Mac size right), fix and refit until the right border is straight and
there is no `WARN`, send it to the user's own number first, then `send.sh <to> art.out`.

## Limits

- **Links sent with AppleScript get only a bare link bubble** (domain and a Safari compass icon, no title or
  image). For a full card, hand the user the URL to paste into Messages themselves.
- AppleScript can't send tapbacks, reactions, edits or unsends. Only text and files.
- Group chats: send to the chat by id (`text chat id "..."`), not to a participant. Not wrapped by `send.sh`.
