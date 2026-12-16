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
