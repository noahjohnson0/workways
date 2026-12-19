---
name: link-previews
description: Make sure a public web page produces a rich link-preview card (Open Graph and Twitter card tags, a 1200x630 og:image) and verify it with scripts/unfurl-check.sh. Use when adding or changing a public page, a site layout or head template, og images, or a site's CDN/WAF/bot settings, and when a shared link shows a bare domain or no image in iMessage, Slack, X, Facebook or LinkedIn.
---

# link-previews

Every public page ships a rich link-preview card, and the work isn't done until `scripts/unfurl-check.sh` passes
on the deployed page. Full rules and gotchas: `docs/methods/link-previews.md`.

## When you add or change a public page

1. Set the page's own tags in the static HTML (layout or template, fed from per-page front matter): `<title>`,
   meta description, canonical, `og:title`, `og:description`, `og:url`, `og:type`, `og:site_name`, `og:image`,
   `og:image:width`, `og:image:height`, `og:image:alt`, `twitter:card=summary_large_image`, `twitter:title`,
   `twitter:description`, `twitter:image`, `twitter:image:alt`.
2. Point `og:image` at an absolute https URL of a 1200x630 JPEG or PNG under 1 MB: the page's own rendered image
   if the site has a render step, else the site-wide fallback.
3. Deploy (preview or production), then run:
   ```bash
   scripts/unfurl-check.sh <url> [url...]
   ```
4. Fix every FAIL. Fix or explain every WARN. Put the result line in the PR or the report.

## When a card is wrong

- Run the check first. A challenge page or 403 for a bot agent means bot protection (Cloudflare Bot Fight Mode,
  WAF rules): allow verified bots on page and image paths. A local challenge can come from your IP, not the
  bot's; confirm with the Facebook Sharing Debugger.
- "No title or meta tags in the raw HTML" means the tags are set by JavaScript. Prerender the head.
- If the check passes and the card is still bare, it is a cache: re-test with `?v=2`, or re-scrape in the
  Facebook Sharing Debugger or LinkedIn Post Inspector.
- A link you sent through AppleScript (`tell application "Messages" to send ...`) shows only
  a bare link bubble (domain and a Safari compass icon, no title or image), however good the tags are. Don't use that to test. Tell the person to paste the link into Messages by
  hand, and say so when you send links for them that way.
