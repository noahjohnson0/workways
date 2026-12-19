# Commit as you build

## Rule

A workflow that will run more than once is designed as reusable from the start and committed from the start. Tools go into git as they are written, not after the project "settles". Outputs never go into git. Nothing is left unclassified.

## The failure that taught it

About 10 agents spent several days building photoreal game cars through a multi-stage asset pipeline. All of its tooling lived untracked in a git worktree under the repo's gitignored `.scratch/` folder: the pipeline driver, every stage, the QA gate, a three.js review viewer, the scripts that start and stop rented cloud GPU lanes, and the agents' status logs. 161 files, none committed. Any routine cleanup of `.scratch/` (which the repo's own rules say anyone may delete at any time) would have erased the whole pipeline, and no other copy existed.

Nobody committed, for four reasons, each of which looked reasonable on its own:

1. **"Commit only when asked" was read as "never commit".** The rule exists to stop agents from committing half-done feature work to someone's branch. It was never meant to stop a tool from being saved. With no one asking, nothing was saved.
2. **The worktree sat in `.scratch/`, so it felt disposable.** Location was taken as classification. A worktree under `.scratch/` is a fine place to work, but the files in it are only as safe as the branch they are committed to.
3. **No agent owned commits.** Each agent assumed the orchestrator would commit, and the orchestrator assumed each stage owner would. Shared ownership meant none.
4. **Tools grew as one-off scripts.** A stage started as `fit_test.py` with a hardcoded path, then got called from the driver, then got a flag, then became load-bearing. At no point did it look like the moment to "make it real", so it never was.

## Tool or output

Ask one question of every file: **if this were deleted, would anyone have to write it again, or could they regenerate it by running something?**

| Tool (commit it) | Output (ignore it) |
|---|---|
| code that runs: drivers, stages, scripts, shaders, viewers | anything a tool writes: renders, meshes, frames, masks, checkpoints |
| config and thresholds a tool reads (QA rows, lane specs, prompts) | logs, caches, build dirs, downloaded models |
| docs: README, the method, QA rules, agent status *conventions* | per-run status JSON, progress files, timing dumps |
| fixtures and small test inputs a tool's tests need | intermediates you can regenerate in minutes |

Gray cases:

- **Status logs written by agents** (`status/<agent>.md`): if another session resumes from them, they are records, commit them. If they are only a heartbeat, ignore them. Pick one and write it in the README.
- **A prompt that produced a good result**: commit it. It is config for a tool (a person or a model).
- **A one-off script**: if it runs twice, it is a tool. Most "one-off" scripts in a multi-day project run twice.
- **Results someone will cite** (a QA table, a benchmark, a chosen seed): needed later, so not `.scratch/`. See below.

## Where each lives

- **Tools**: committed on a real branch (not `exp/*`, not detached), pushed. Generalized as they are written: paths come from arguments or config, never hardcoded to one asset or one machine.
- **Outputs**: a gitignored `.scratch/` (or the tool's own ignored `out/`). Anyone may delete them at any time, so nothing committed may point into them.
- **Data needed later** (evidence a doc cites, chosen seeds, reference sets, final assets, results): small text goes in the repo (`docs/`, `records/`, `fixtures/`). Large or binary goes to shared storage (a NAS, a bucket) with a committed pointer file: what it is, its path, size and sha256.

Decide the home when the file is created, not at cleanup.

A worktree under `.scratch/` is fine for working in. What makes its files safe is the branch they are committed to and whether that branch is pushed, not where the folder sits.

## Reusable from the start

When a workflow will run on more than one input (more than one asset, more than one machine, more than one agent), build it that way on day one:

- One entry point (`make_<thing>.py <input>` or a `Makefile` target) that runs the stages in order, with each stage also runnable alone.
- Inputs as arguments or a config file per input; no paths baked into code.
- A `README.md` in the tool's folder from the first commit: what it does, how to run one input end to end, where outputs land, what each stage reads and writes.
- Thresholds and gates in a committed file (QA rows), not in an agent's head or a chat.

It costs about the same as the one-off version, and it is the only version another agent can pick up.

## Commit cadence for multi-agent work

- **One shared working branch** for the project (`feat/<project>`), pushed on day one, in a worktree all agents can see. Or one branch per agent off it, merged back by PR. Either works; pick one at kickoff.
- **Each agent commits its own tool changes after each working step**: a stage that now runs, a fix that passes, a new flag. Small commits, its own files only, a message saying what changed. Then push.
- **Commit tools, not outputs.** `git add <paths>` for the files you changed, never `git add -A` in a folder full of renders.
- **PRs into main** at natural checkpoints (a stage complete, a gate passing), not one giant PR at the end. If main is protected, that is the only way in anyway.
- **"Commit only when asked" does not apply to tools you built.** It applies to the user's feature work. In a repo whose AGENTS.md says to commit as you build, the standing instruction is the ask.

## Orchestrator checklist at kickoff

Before the first agent starts building:

- [ ] Branch: create `feat/<project>`, push it, and decide shared-branch vs. branch-per-agent.
- [ ] Ignore rules: `.scratch/`, the tools' `out/` dirs, logs, caches and large binaries are in `.gitignore`. Run `git status` in the work tree: everything listed should be something you mean to commit.
- [ ] README skeleton in the tool folder: purpose, the stage list, how to run one input, where outputs go, where needed-later data goes.
- [ ] Who commits: every agent commits its own changes after each step. Write that into each agent's brief, not only into AGENTS.md.
- [ ] Where needed-later data goes (repo path or storage path plus pointer file), written in the README.
- [ ] The audit (below) wired into a hook or a periodic check.

## Periodic "untracked tools" audit

`scripts/untracked-tools-audit.sh` lists source-like files that are neither tracked nor ignored, in the main worktree and in every linked worktree, including the ones under `.scratch/`. It exits 1 if it finds any, so it can gate a hook or a cron job.

```bash
scripts/untracked-tools-audit.sh                 # untracked, not ignored
scripts/untracked-tools-audit.sh --ignored       # also scripts hidden in ignored folders
scripts/untracked-tools-audit.sh --unpushed      # also worktrees with commits on no remote
scripts/untracked-tools-audit.sh --exclude 'fixtures/*.json' -q
```

Every finding has one of two fixes: commit it (it is a tool), or add it to `.gitignore` (it is an output). Both make the next run clean. An `--exclude` is for the rare file that is neither, not a way to silence the audit.

Run it:

- at the end of every agent's working step (put it in the AGENTS.md block),
- from the orchestrator at each check-in, with `--ignored --unpushed`,
- before any cleanup of `.scratch/` or worktrees: a non-zero exit means stop.

Example hook (`.git/hooks/pre-push`, or the agent harness's stop hook):

```bash
#!/usr/bin/env bash
scripts/untracked-tools-audit.sh -q || { echo "commit or ignore the files above first"; exit 1; }
```

## Gotchas

- **`git status` in the main checkout says nothing about other worktrees.** Each linked worktree has its own untracked files, and a worktree under an ignored folder is invisible from the main one. The audit walks `git worktree list` for that reason.
- **Ignored is not the same as safe.** `.scratch/` being ignored means git will never warn you about a tool sitting in it. `--ignored` finds those.
- **Committed but unpushed is one disk away from lost.** A worktree gc or a dead disk takes local-only commits with it. Push the working branch, and use `--unpushed` to catch the ones that were not.
- **Nested repos.** A folder that is its own git repo shows up as `dir/ (nested repo, not tracked here)`. Either make it a submodule, ignore it, or move it out.
