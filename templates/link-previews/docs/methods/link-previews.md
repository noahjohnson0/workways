# Link previews: every public page unfurls

Every public page on a site ships a rich link-preview card: title, description and a large image when the link is
pasted into iMessage, Slack, X, Facebook, LinkedIn, Discord or WhatsApp. A site isn't done until
`scripts/unfurl-check.sh` passes on every public page it adds or changes.

A link with no card shows up as a bare domain in a grey box. People skip it, and it looks like a broken or spam
site. The tags cost a few lines per page, and the check takes seconds.

## 1. The tags, per page

Every page gets its own values. Copying the home page's tags onto an article gives every article the home page's
card.

```html
<head>
  <title>Benchmarking on a quiet Mac | example.com</title>
  <meta name="description" content="One or two sentences, under about 160 characters.">
  <link rel="canonical" href="https://example.com/blog/quiet-mac/">

  <meta property="og:type" content="article">            <!-- website for the home page -->
  <meta property="og:site_name" content="example.com">
  <meta property="og:title" content="Benchmarking on a quiet Mac">
  <meta property="og:description" content="Same idea as the meta description; can be shorter.">
  <meta property="og:url" content="https://example.com/blog/quiet-mac/">
  <meta property="og:image" content="https://example.com/og/quiet-mac.jpg">
  <meta property="og:image:width" content="1200">
  <meta property="og:image:height" content="630">
  <meta property="og:image:alt" content="What the image shows, in words.">

  <meta name="twitter:card" content="summary_large_image">
  <meta name="twitter:title" content="Benchmarking on a quiet Mac">
  <meta name="twitter:description" content="Same as og:description.">
  <meta name="twitter:image" content="https://example.com/og/quiet-mac.jpg">
  <meta name="twitter:image:alt" content="What the image shows, in words.">
</head>
```

- `og:url` and `<link rel="canonical">` are the same absolute https URL, the one you want shared (trailing slash
  and all). Clients key their cache on it.
- `og:title` is the page's own title without the site suffix; `og:site_name` carries the site.
- `og:type` is `article` for posts and `website` for the home page and index pages.
- `og:image` and `twitter:image` are absolute https URLs. Bots do not resolve relative paths.
- `og:image:width` and `og:image:height` match the real file. They let Facebook and others lay out the card on
  the first share instead of fetching the image first.
- `twitter:card` is `summary_large_image`. `summary` gives a small square thumbnail.
- `twitter:*` falls back to `og:*` on X, but set both. Different clients read different sets, and the check below
  requires both.

Generate the tags from one place (the layout or template) from per-page front matter, so a new page can't ship
without them.

## 2. The image

- 1200x630 (1.91:1). Smaller than 600x315 and most clients show a small card or none.
- JPEG or PNG. JPEG for photos and gradients, PNG for flat art and text. WebP and SVG are not read everywhere.
- Under 1 MB, ideally 100 to 300 KB. Clients drop images over about 5 MB, and slow ones time out on large ones.
- Served with status 200 and an `image/*` content type, to an anonymous request. No auth, no cookie wall, no
  redirect chain (point the tag at the final URL), no bot challenge.
- Keep text and logos inside the center area. Clients crop to their own ratios: iMessage and WhatsApp show it
  smaller, some crop the sides.

### Per-page images

Articles get their own image where practical: the title set on the site's background, rendered at build time.
One site-wide fallback image covers every page that has none. A build step renders an HTML template per page,
for example with Playwright:

```js
// scripts/render-og.mjs: one 1200x630 JPEG per post, from an HTML card template.
import { chromium } from 'playwright';
import { readFile, writeFile } from 'node:fs/promises';

const posts = JSON.parse(await readFile('content/posts.json', 'utf8')); // [{ slug, title }]
const template = await readFile('og/card.html', 'utf8');                // has {{title}}
const browser = await chromium.launch();
const page = await browser.newPage({ viewport: { width: 1200, height: 630 } });
for (const p of posts) {
  await page.setContent(template.replace('{{title}}', p.title), { waitUntil: 'networkidle' });
  await writeFile(`public/og/${p.slug}.jpg`, await page.screenshot({ type: 'jpeg', quality: 85 }));
}
await browser.close();
```

Escape the title before it goes into the template. Commit the template and the script; the rendered images are
build output.

## 3. Gotchas

- **Bot protection blocks the bots.** Cloudflare Bot Fight Mode, Super Bot Fight Mode set to block or challenge,
  Under Attack mode, managed challenges and WAF rules keyed on user agent or country can serve
  `facebookexternalhit`, `Twitterbot`, `Slackbot` or the iMessage fetcher a challenge page instead of the HTML or
  the image. The card then comes out bare, or with no image. Allow verified bots on page and image paths (a WAF
  skip rule on `cf.client.bot`), or turn the feature off. On the Free plan, Bot Fight Mode can't be skipped by a
  WAF rule, only switched off. Cloudflare verifies bots by source IP, so the check below, run from your machine
  with a bot user agent, can be challenged when the real bot is not, or the other way round: confirm with the
  Facebook Sharing Debugger, which fetches from Facebook's network.
- **Tags set by JavaScript.** Preview bots don't run JavaScript. A single-page app that writes `<meta>` tags at
  runtime (react-helmet without prerendering, a client-side router) shows every route with the tags in the static
  `index.html`, or none. Prerender or server-render the `<head>` per route. The check reads the raw HTML, which
  is what the bots read.
- **Relative image URLs.** `og:image="/og.jpg"` works in a browser and fails in every bot.
- **Image too big.** Over about 5 MB the image is dropped and the card has text only. Over 1 MB some clients time
  out on a slow link.
- **Slow first byte.** Bots give up after a few seconds. A cold serverless function or a slow origin behind no
  cache can lose the card. The check warns over 2 s.
- **Different HTML per user agent.** A server that sends bots a stripped page, or a consent wall to unknown
  agents, can lose the tags for one bot only. The check fetches with each bot's user agent and compares.
- **Caches.** Every client caches the card per URL, so fixing the tags doesn't fix a card already shown.
  - iMessage builds the card on the sender's device when the link is sent and caches it per URL there; the
    recipient never fetches. Re-test with a query string the device hasn't seen (`?v=2`).
  - Facebook: Sharing Debugger (developers.facebook.com/tools/debug), "Scrape Again".
  - LinkedIn: Post Inspector (linkedin.com/post-inspector) re-fetches on inspect.
  - Slack and Discord cache for a while; a new query string gets a fresh fetch.
- **Links sent through AppleScript get only a bare link bubble.** Measured on macOS, 2026-12-19: a link sent with
  `tell application "Messages" to send "https://..." to buddy ...` arrives with no rich-link payload. In
  `~/Library/Messages/chat.db` the message has no `com.apple.messages.URLBalloonProvider` balloon and a null
  `payload_data`, while the same link typed or pasted into Messages gets the balloon and a payload. The message shows
  a bare link bubble (domain and a Safari compass icon, no title or image) even when the page's tags are correct (seen 2026-12-19, smalti.dev/download/). Test previews by pasting the link into Messages
  by hand. An agent that sends links for a person should tell them the card won't render, or leave the send to
  them.

## 4. The check

```bash
scripts/unfurl-check.sh https://example.com/ https://example.com/blog/quiet-mac/
scripts/unfurl-check.sh --quiet $(cat urls.txt)   # only WARN/FAIL lines
```

For each URL it:

1. fetches the page as `facebookexternalhit/1.1`, `Twitterbot/1.0`, `Slackbot-LinkExpanding 1.0` and the
   iMessage agent (Safari plus `facebookexternalhit` and `Twitterbot`), and checks status 200, no challenge page,
   time to first byte (warns over 2 s), redirects (warns), and that every bot got the tags;
2. checks the raw HTML for `<title>`, meta description, `og:title`, `og:description`, `og:url`, `og:type`,
   `og:site_name`, `og:image`, `og:image:width`, `og:image:height`, `og:image:alt`, `twitter:card`
   (`summary_large_image`), `twitter:title`, `twitter:description`, `twitter:image` and `twitter:image:alt`;
   `og:url` must be absolute https, and it warns when `og:url` or the canonical differ from the checked URL;
3. fetches `og:image` (and `twitter:image` if different) with each bot agent and checks absolute https, status
   200, an `image/*` content type (warns on anything but JPEG or PNG), size (warns over 1 MB, fails over 5 MB),
   and dimensions (fails under 600x315, warns if not 1200x630, warns if the declared width and height disagree).

It exits 1 if any check failed, with a PASS/WARN/FAIL line per check. Needs `curl` and `perl`; image dimensions
come from `sips` on macOS, else `file`, else `python3`, and become a warning if none can read them.

Passing the check means the bots get what they need. It doesn't show you the card. Before calling a new site or
a new page template done, also look at the real card once: paste the link into Messages by hand, and run it
through the Facebook Sharing Debugger.

## 5. AGENTS.md block

Paste into the repo's `AGENTS.md`:

```markdown
### Link previews

- Every public page has its own `<title>`, meta description, canonical, `og:title`, `og:description`, `og:url`,
  `og:type`, `og:site_name`, `og:image` (absolute https, 1200x630 JPEG/PNG, under 1 MB), `og:image:width`,
  `og:image:height`, `og:image:alt`, and `twitter:card=summary_large_image` with `twitter:title`,
  `twitter:description`, `twitter:image`, `twitter:image:alt`. In the static HTML, not set by JavaScript.
- Any change that adds or changes a public page, its template or the site's hosting/WAF settings runs
  `scripts/unfurl-check.sh <url>` on the deployed page (preview or production) before the work is called done.
  Paste the result line in the PR. A FAIL blocks; a WARN gets fixed or explained.
- Test the real card by pasting the link into Messages by hand. A link sent with AppleScript shows
  a bare link bubble (domain and a Safari compass icon, no title or image), whatever the tags say.
- See `docs/methods/link-previews.md` for the image rules, caches and bot-protection gotchas.
```
