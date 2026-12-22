# Worktree hygiene: mark experiments as throwaway

## Problem

Coding agents make a worktree and a branch for every idea they try, and almost never remove them. A few weeks of this left one repo with 998 worktrees and 954 local-only branches; one agent alone made about 940 worktrees under its scratch folder. Nothing about any of them said "experiment", so cleanup had nothing to go on. A branch that was never pushed might be a dead end or the only copy of a week of work, and the only way to tell was to read each one.

The fix is to mark throwaway work at creation time, in a way a script can read, and to keep the one thing an experiment produces that matters: its result.

## Convention

**An experiment is anything not meant to be pushed.** It takes one of two shapes, and nothing else:

```bash
# detached: no branch at all (preferred for one-shot tries)
git worktree add --detach .scratch/wt/<agent>-<name> origin/main

# exp branch: when you need a name to come back to
git worktree add -b exp/<agent>/<name> .scratch/wt/<agent>-<name> origin/main
```

- `<agent>` is who made it (`claude`, `codex`, `cursor`, a person's handle), so a cleanup can be scoped to one agent's mess.
- Experiment worktrees live under `.scratch/`, which is gitignored. Add `.scratch/` to `.gitignore` if it is missing.
- Commit inside an experiment freely. Do not push `exp/*` branches; a pushed experiment is not throwaway anymore.

**Before removing an experiment, record its result** in `docs/experiments.md` (committed, on a real branch), one entry per experiment:

```markdown
## 2026-12-16 codex/batch-size-sweep
- Question: does batch 64 beat 32 on the nightly eval?
- Result: no, +0.2% accuracy, 1.8x memory. Keep 32.
- Ref: exp-archive/codex/batch-size-sweep-1a2b3c4 (tag), or "none: nothing worth keeping"
```

The result is the deliverable. The worktree is not: once the entry is written, the worktree can go.

**Real work uses a normal branch** (`feat/...`, `fix/...`, anything outside `exp/`) and gets pushed early (`git push -u origin HEAD`), so the remote holds a copy and the branch is never "local-only". To promote an experiment that worked, rename it inside its worktree and push:

```bash
git switch -c feat/<name>      # from a detached experiment
git branch -m feat/<name>      # from an exp/* branch
git push -u origin HEAD
```

A worktree on a normal branch is real work by definition. Cleanup never touches it.

## The gc script

`scripts/wt-gc.sh` removes experiment worktrees and branches that are safe to remove, and nothing else. Dry run by default:

```bash
scripts/wt-gc.sh                 # print the plan
scripts/wt-gc.sh --apply         # do it
scripts/wt-gc.sh --hours 72 --apply --archive bundle
```

A worktree is removed only if all of these hold:

| Check | Why |
|---|---|
| detached, or on an `exp/*` branch | the mark; normal branches are never candidates |
| not the main worktree, not locked | `git worktree lock` is the manual "keep" |
| no rebase, merge, cherry-pick, revert or bisect in progress | a rebase in progress is detached too, and looks like an experiment |
| idle for `--hours` (default 24) | newest of: the worktree's HEAD, index and reflog mtimes, the directory mtime, the HEAD commit time |
| no process has its cwd inside it | an agent or shell still sitting in it |
| clean: no tracked changes, no untracked files | untracked files may be the result nobody wrote down |

Before removing, it archives commits that would otherwise be lost: anything no surviving ref reaches (a remote-tracking branch, a tag, or a local branch outside `exp/`). `--archive tag` (default) makes a lightweight tag `exp-archive/<agent>/<name>-<sha>` or `exp-archive/detached/<dir>-<sha>`. `--archive bundle` writes a verified bundle to `<git-common-dir>/wt-gc-bundles/` instead, which keeps the repo's tag list clean. A commit that is already on the remote is not archived.

Then it removes the worktree with plain `git worktree remove` (no `--force`, so git refuses anything dirty a second time), deletes its `exp/*` branch, and does the same archive-then-delete for `exp/*` branches that have no worktree and have been idle for `--hours` (tip commit time or branch reflog mtime). Stale entries whose directory is already gone are pruned.

It costs about 0.1 s per worktree, so a repo with 1000 takes a couple of minutes. Run it by hand, or nightly from cron or launchd once the dry run looks right.

## Cleaning up a repo that predates the convention

The script only sees the mark, so legacy worktrees on unmarked branches are all kept. Triage them once:

1. `git branch --no-merged origin/main` and `git for-each-ref --sort=committerdate refs/heads` show what is local-only and how old it is.
2. For a group you have checked is throwaway (for example everything one agent made under its scratch folder), rename the branches into the convention: `git branch -m <old> exp/<agent>/<old>`.
3. Run the dry run, read it, then `--apply`. Unpushed commits end up in tags or bundles, so a wrong guess in step 2 is recoverable.

## Gotchas

- **`git status` writes the index.** Its opportunistic index refresh updates the index mtime, which would reset the idle clock every time the dry run looks at a worktree. The script sets `GIT_OPTIONAL_LOCKS=0`. Any tool that polls worktrees should too.
- **The busy check is cwd only.** An agent whose shell sits in the main checkout but edits files in a worktree has no process inside it. The idle age covers that case; keep `--hours` longer than an agent's longest pause.
- **`lsof` sees only your own processes** unless run as root. On Linux the script reads `/proc/*/cwd`; with neither available it removes nothing.
- **Ignored files are deleted with the worktree.** `git worktree remove` refuses on tracked changes and untracked files but not on ignored ones (build output, `node_modules`). Anything worth keeping belongs in `docs/experiments.md` or a commit, not in an ignored file.
- **Archive tags are local.** They protect against the gc, not against losing the machine. `git push origin 'refs/tags/exp-archive/*'` if they matter, and delete old ones once their results are recorded: `git tag -l 'exp-archive/*' | xargs git tag -d`.
- **Path symlinks.** On macOS `/tmp` and `/var` are symlinks into `/private`; process cwds are reported as physical paths, so the script compares against `pwd -P`.
- **An agent cannot delete the checkout its session is in.** Claude Code refuses `rm -rf` on the session's working directory, its additional directories and their parents. A permission rule cannot allow it, only a person can. Two details make this cost more than one failed delete. The shell's `cd` carries over between commands, so one `cd <checkout>` early on makes that checkout the working directory. And the whole command is refused, so a commit or push chained in front of the `rm` does not run either. Stepping out in the same command (`cd .. && rm -rf <checkout>`) was refused too. What works:

  ```bash
  (cd <checkout> && <edit, test, commit, push>)   # subshell: the session stays where it was
  ```
  ```bash
  rm -rf <checkout>                               # a separate command, nothing chained to it
  ```

  If the session is already inside, move out in one command and delete in the next. If the delete is still refused, leave it to the user and say which folder and why. Do not hide it in a script.
