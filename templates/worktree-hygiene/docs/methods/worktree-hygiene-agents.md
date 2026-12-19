# AGENTS.md snippet: worktree hygiene

Paste the block below into the `## Rules` section of your repo's `AGENTS.md`. It is the
short form of `docs/methods/worktree-hygiene.md`, which has the reasoning and the gc details.

```markdown
### Worktrees and branches

- Experiments (anything you are not going to push) use a detached worktree or an
  `exp/<agent>/<name>` branch, in `<repo>-worktrees/` next to the repo:
  `git worktree add --detach ../<repo>-worktrees/<agent>-<name> origin/main`
  `git worktree add -b exp/<agent>/<name> ../<repo>-worktrees/<agent>-<name> origin/main`
- Never push an `exp/*` branch. To keep an experiment, rename it to a normal branch
  (`git switch -c feat/<name>` or `git branch -m feat/<name>`) and push it.
- Before you remove an experiment, add its question, result and ref to
  `docs/experiments.md` and commit that on a real branch. "Nothing worth keeping" is a result.
- Real work is a normal branch, pushed early with `git push -u origin HEAD`.
- `scripts/wt-gc.sh` removes idle, clean experiment worktrees and `exp/*` branches,
  archiving unpushed commits as `exp-archive/*` tags first. Dry run by default; `--apply` to act.
  It never touches a normal branch. `git worktree lock` keeps an experiment you still need.
```
