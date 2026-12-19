# One instructions file: AGENTS.md, with CLAUDE.md as a stub

## The rule

`AGENTS.md` holds everything an agent needs: rules, layout, commands, gotchas.
`CLAUDE.md` is a two-line stub that imports it:

```markdown
@AGENTS.md

AGENTS.md is the source for this repo's agent instructions. Edit it there; this file only imports it.
```

## Why

- `AGENTS.md` is the shared convention. Codex, Cursor, Gemini CLI and others read it.
  Claude Code reads `CLAUDE.md`, and the `@AGENTS.md` line pulls the same text in.
- Two full files drift. A rule added to one is missing for the agents that read the other.
  It shows up as one agent following a rule another agent has never seen.
- One file means one place to add a gotcha when it happens.

## Migrating a repo that has both

1. Put `AGENTS.md`'s existing rules first, then everything from `CLAUDE.md` below them.
   Drop nothing; merge duplicates.
2. Replace `CLAUDE.md` with the stub above.
3. Grep for `CLAUDE.md` in scripts, tests, docs and CI (doc checkers, "see CLAUDE.md"
   comments) and point them at `AGENTS.md`.
4. Tell every agent working in the repo, in whatever channel they read: write to
   `AGENTS.md` from now on, and rebase to pick up the move.

## Conflicts on other branches

Branches that added lines to `CLAUDE.md` before the move conflict on rebase. Keep the stub,
and move the branch's added lines into the matching section of `AGENTS.md`.

## Linking methods

Methods docs from other clusters (`docs/methods/*.md`) get one line in `AGENTS.md`
saying when to read them, for example
"Before touching netcode, read docs/methods/godot-coop.md."

## The owner answers once

An agent's private memory is read by that agent, on that account, on that machine. A second account, another tool or
a subagent never sees it, so the owner gets the same question again. Any answer that outlives the session goes into
`AGENTS.md` the same hour. Keep one section for it, for example "What the owner has already answered":

- What may be tested or changed without asking, on which device, and the few things that are off limits.
- Which machine is for heavy work and which one is the owner's daily driver. Subagents need this most: they start
  builds and containers without knowing whose machine it is.
- What counts as good enough: identical output, or the same capability by a named test.
- What has to be shown before it leaves the house: comments on other people's pull requests, posts, releases.

Two habits that go with it:

- Ask only for decisions and for things that need hands, all in one message. A test that needs the owner to tap,
  unlock or watch is not finished yet.
- Once in a while, read back the owner's own messages across all sessions and look for an instruction given twice.
  Each one is a missing line in `AGENTS.md`.
