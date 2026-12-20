# Result tabs stay open for the human

## Problem

An agent driving the user's real browser (OpenCode Browse, a CDP attach, an extension) is usually told to close the tabs it opened when it finishes. Applied to every tab, that rule also closes the page the task was for: the listing the agent recommended, the product to buy, the doc it found, the form the user still has to finish. The user reads "found it, here is the cheapest one" and the page is already gone. They have to ask again, and the agent has to find it again.

This happened repeatedly before it was written down. One case: an agent searched eBay for a matching RAM stick, picked the cheapest listing from a reliable seller, reported it, and closed the tab with the rest.

## Rule

Only close a tab if the user is not obviously going to look at it or buy from it.

- **Keep**: any page the user will obviously look at or buy from (a listing, product, cart, search result, doc, form to finish, a page that needs their login or payment). Leave it open, and give its URL in the reply.
- **Close**: tabs the user clearly won't use (scratch searches, scraped detail pages, intermediate pages, failed attempts).

When the browser tool supports it, open the result tab so it survives the idle cleanup. With OpenCode Browse that is the `tabs` tool, action `new`, with `keepOpen: true`, or re-open the final URL that way before ending. Agent tabs without it can be closed by the extension's idle timeout even if the agent never closes them.

This rule overrides a tool's generic "close the tabs you opened" instruction. Put it in the user's global agent instructions (CLAUDE.md / AGENTS.md) next to the browser rules so it wins.

## Checklist at the end of a browser task

1. Which tabs will the user obviously look at or buy from? Keep them (keepOpen), and bring the main one to the front if the tool allows.
2. Close the other tabs you opened.
3. In the reply, name the page and paste its URL, so the user can find it even if the tab is lost.
