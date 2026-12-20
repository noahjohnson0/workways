# Method: OpenCode Browse, the default route

Use this first. [OpenCode Browse](https://opencode.ai/product/browse) (source:
[anomalyco/browse](https://github.com/anomalyco/browse)) is a Chrome extension plus a
`browse` CLI and MCP server. Agents drive your actual daily-driver browser, with your
tabs, logins and extensions, and no launch flags. It works with any MCP client (Claude
Code, Codex, Cursor, OpenCode) and from plain shell scripts.

The other two routes in this cluster are fallbacks:

| | OpenCode Browse (this doc) | Claude-in-Chrome extension | CDP attach |
|---|---|---|---|
| Browser you drive | your real one, default profile | your real one, default profile | a second Chrome on a throwaway profile |
| Your existing logins | yes | yes | no, sign in per site |
| Launch flags | none | none | `--remote-debugging-port` + `--user-data-dir` |
| Agents | any MCP client, plus a CLI | Claude Code only | any CDP client |
| Script result size | up to 100k characters | cut at about 1100 characters | no fixed cap |
| Use it when | almost always | Browse is not installed | you want a disposable, clean browser |

## Setup

1. Install the extension from the Chrome Web Store (link on the product page; `browse
   extension` prints it too). It works in Chrome, Edge, Brave, Arc, Vivaldi, Opera and
   Chromium.
2. Install the CLI and register it with your agents. The extension walks you through
   this; to do it by hand, use one of:
   ```bash
   curl -fsSL https://opencode.ai/browse/install | bash
   npm install -g @opencode/browse && browse install
   ```
   `browse install -a claude codex` limits it to the agents you name.
3. Check it: `browse status` should show `Relay: running` and `Extension: connected`.
   The relay listens on `127.0.0.1:19988` and agents start it on demand.

## Working pattern (CLI)

Every call names a tab. `navigate` opens a background tab and returns its id:

```bash
browse navigate https://example.com          # JSON with "tab": 834900562
browse snapshot --tab 834900562              # outline with refs: link "Learn more" [ref=e1]
browse click e1 --tab 834900562
browse eval --tab 834900562 --expression 'document.title'
browse tabs close --tab 834900562            # close only tabs the user won't look at or buy from (result-tabs)
```

- **Scrape with `eval` returning JSON, not `snapshot`.** A snapshot is for deciding
  what to click. For data, return only the fields you need from `eval`.
- **`eval` runs in an isolated world by default.** It sees the DOM but not the page's
  JS globals. Pass `--world main` to read framework state or `window` variables.
- **Results over 100k characters are cut** (value becomes null, `truncated` says why).
  Fetch big pages one per call, or write to disk from the caller.
- **Multi-step flows go in one `execute` call.** `browse execute --code '...'` runs a
  Playwright-style script (`page.goto`, `page.locator(...).click()`, `snapshot()`,
  `ref("e12")`) in a sandbox on the relay. It has no Node, `fs` or `fetch`; use
  `page.evaluate` for in-page fetches. Pass `--tab` to continue in the same tab.
- **Named tabs for parallel work.** `browse tabs new` takes a chosen id such as
  `scan-a`, so fan-out scanners (see `scrape-fanout.md`) each keep their own tab
  without passing numbers around.
- **Logins, 2FA, captchas, payments: hand off.** `browse handoff --tab <id> --message
  "Sign in, then click Continue."` shows a card in the tab and waits for the user.
  Don't retry-loop a bot challenge.

From an MCP client the same tools appear as MCP tools; `browse mcp --tools execute`
exposes only `execute` (plus `status` and `tabs`), which is the default for non-OpenCode
agents.

## Gotchas

- `navigator.webdriver` reads `false` in Browse tabs, so the automation-flag tells
  described in `browser-attach.md` do not apply. Edge bot protection (Akamai,
  Cloudflare, PerimeterX) still can, and the per-site files under `sites/` still hold.
- Some sites enforce Trusted Types and block `DOMParser` inside `eval` (Gmail is one).
  Return the raw HTML and parse it on your side.
- Agent tabs open in the background in a collapsed tab group, and close after an idle
  timeout set in the extension's options (`browse settings`). Don't rely on a tab
  surviving a long pause; re-navigate if it is gone.
- Same rule as every route: read and browse only. Don't message, buy or post as the
  user unless they explicitly ask for that action.
