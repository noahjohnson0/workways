# AGENTS.md snippet: commit as you build

Paste the block below into the `## Rules` section of your repo's `AGENTS.md`. It is the
short form of `docs/methods/commit-as-you-build.md`, which has the reasoning and the failure
that taught it.

```markdown
### Commit tools as you build them

- A workflow that will run more than once is built reusable from the start (one entry
  point, inputs as arguments or config, a README in its folder) and committed from the start.
- Every file is a tool (commit it) or an output (ignore it). Tools: code, config, thresholds,
  prompts, docs. Outputs: renders, meshes, logs, caches, per-run status. Data someone will
  cite later goes in `docs/` or `records/`, or to shared storage with a committed pointer.
- Commit your own tool changes after each working step (`git add <your paths>`, never
  `git add -A` in an output folder) and push the working branch. "Commit only when asked"
  covers the user's feature work, not tools you wrote; this rule is the ask.
- A worktree under `.scratch/` is a fine place to work, but its files are only safe once
  committed to a real branch and pushed. Location is not classification.
- Before ending a step, and before any cleanup, run `scripts/untracked-tools-audit.sh`.
  Exit 1 means commit or ignore what it lists first.
```
