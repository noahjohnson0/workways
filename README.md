<table border="0" cellspacing="0" cellpadding="0">
<tr>
<td width="220" valign="middle">
<picture>
<source media="(prefers-color-scheme: dark)" srcset="docs/assets/logo-dark.png">
<img src="docs/assets/logo-light.png" alt="workways" width="200">
</picture>
</td>
<td valign="middle"><h1>W&nbsp;O&nbsp;R&nbsp;K&nbsp;W&nbsp;A&nbsp;Y&nbsp;S</h1></td>
</tr>
</table>

**Agentic workflows, skills, and methods for AI coding agents.** Battle-tested patterns pulled out of real Claude Code projects and packaged so you can drop them into your own. Most clusters ship a ready-to-use `.claude/` skill or an `AGENTS.md`-linkable method, so your agent picks up the capability the moment it lands: drive a real logged-in browser, run parallel e2e suites, attach screenshots to PRs, see UI options side by side.

Distributed as a scaffolder, not a runtime dependency: `npx workways add <cluster>` copies the files into your repo so you own and edit them, instead of depending on `workways` at runtime.

## Demo

![workways CLI](docs/assets/screenshot.png)

## Quickstart

```bash
npx workways list                  # see available clusters
npx workways add pr-screenshots    # copy one cluster into cwd
npx workways add --all             # copy everything
```

Flags: `--dest <dir>`, `--force`, `--dry-run`.

## Clusters

### calibrated-gates

- `docs/methods/calibrated-gates.md`: calibrate every gate row on a human-approved exemplar, pair gate pass with reviewer verdict, scripted manoeuvre suites in real-world bands for feel, live tuning knobs, and stalled-agent alerts. Each rule comes with what skipping it cost.

### `method`
Shipping methodology: atomic-PR, ephemeral worktree, manual-QA gate, PR-screenshot rule. Drops a `docs/methods/` Markdown bundle you can adapt and link from your `AGENTS.md` / `CONTRIBUTING.md`.

### `dark-default`

Anything rendered for a person (HTML previews, reports, dashboards, charts) starts dark. Light is what the viewer asks for, never the default.

- `docs/methods/dark-default.md` — CSS for pages, a theme-aware SVG chart pattern that GitHub renders in both modes, raster rule

### `agents-md`
One instructions file for every coding agent. `AGENTS.md` holds the rules, layout, commands and gotchas; `CLAUDE.md` is a two-line stub that imports it with `@AGENTS.md`, so Claude Code and the agents that read `AGENTS.md` see the same text.
- `AGENTS.md` — section skeleton (rules, layout, commands, gotchas)
- `CLAUDE.md` — the stub
- `docs/methods/agents-md.md` — why, how to migrate a repo that has both, and how to fix branches that conflict on the move, and a section for answers the owner has given once, so no other agent or account asks again

### `pr-screenshots`
End-to-end pipeline for embedding screenshots/videos in **private-repo** PR descriptions:
- `scripts/screenshot.sh` — iOS-sim screenshot helper, names by branch + route
- `scripts/record-webm.mjs` — record a headless webm of a local page with Playwright, optionally driving a control on a timer (cycling a `serveoptions` picker, demoing a flow); yields stills from the same run
- `scripts/gh-attach/` — Playwright wrapper that borrows your Chrome session, uploads to `github.com/user-attachments`, and rewrites the PR body in place
- `docs/methods/pr-screenshots.md` — the convention
- `docs/methods/headless-webm.md` — the headless-recording gotchas (recordVideo on the context, close-to-flush, VP8→VP9 re-encode, size vs deviceScaleFactor)

### `rn-e2e`
Full parallel-Appium-on-iOS toolkit for React Native / Expo apps — run multiple e2e suites concurrently from separate worktrees without sim, Metro, or DerivedData collisions:
- `scripts/sim-lock/` — auto-discovers a free iOS sim from a candidate list, boots it, holds a UDID-keyed lock; exports `IOS_UDID` / `IOS_DEVICE_NAME`
- `scripts/metro-lock/` — allocates a free Metro port from a range, holds a port-keyed lock; `with-derived-data.sh` redirects Xcode `DerivedData` into a per-worktree dir so parallel `expo run:ios` builds don't corrupt each other
- `scripts/e2e/run-with-metro.sh` — spawns `expo start` on the locked port, waits for `/status`, runs wdio, tears Metro down on exit (`E2E_METRO_EXTERNAL=1` to skip)
- `e2e/` — wdio + Mocha harness with per-spec webm recording (`startRecordingScreen` → ffmpeg → `e2e/recordings/`), native-build and Expo-Go wdio configs, accessibility-id selector helpers, and a `version-footer` spec that asserts build-mode-aware version strings
- `docs/methods/parallel-appium.md` — composition diagram, the Metro-port-baked-into-`.app` gotcha (and the `buildReactNativeFromSource: true` workaround), and conventions for reserving a sim for manual QA

### `browser-attach`
Drive the user's **real, logged-in browser** instead of letting an automation MCP
spawn its own flagged one. The default route is [OpenCode Browse](https://opencode.ai/product/browse):
a Chrome extension plus a `browse` CLI/MCP that any agent can use on your actual
browser, with your logins and no launch flags. The Claude-in-Chrome extension and
CDP attach to a second Chrome are documented as fallbacks. Ships a Claude skill
with **lazy-loaded per-site subskills**:
- `docs/methods/opencode-browse.md` — the default route: setup, the tab-id CLI
  pattern (`navigate`, `snapshot`, `eval`, `handoff`), `execute` scripts, named tabs
  for parallel scanners, the routing table against the two fallbacks, and gotchas
- `.claude/skills/browser-attach/SKILL.md` — the attach setup (debug port +
  non-default profile for Chrome 136+, `--browserUrl` MCP arg, restart) and the
  scrape-with-`evaluate_script` working pattern
- `.claude/skills/browser-attach/sites/ebay.md` — Akamai `/sch` "Access Denied"
  and the search-from-homepage workaround; result selectors; query params
- `.claude/skills/browser-attach/sites/facebook.md` — Marketplace login,
  location-scoped URLs, the `radius` param being in **kilometres**, when to drop
  lat/long entirely, why brand-name queries lose to generic ones, "Partner
  listing" ≠ local, scroll-to-load, obfuscated-class scraping, and the
  Claude-in-Chrome extension's truncation / batch-timeout / blocked-result limits
- `.claude/skills/browser-attach/sites/_new-site.md` — stub for the next site
- `docs/methods/browser-attach.md` — the method, including what it does/doesn't
  defeat (beats the flag; not Akamai/Cloudflare/Turnstile or Google sign-in)
- `docs/methods/chrome-native-attach.md` — the **other** route: the
  Claude-in-Chrome extension over native messaging, which drives your actual
  daily-driver Chrome with your real logins and zero launch flags. Includes the
  routing table for choosing between the two, why Chrome 136+ makes CDP-on-the-
  default-profile a permanent dead end, the extension → native host → CLI
  connection path, a "not connected" diagnosis list (unrestarted Chrome, account
  mismatch, stale version-pinned host wrapper, MDM native-messaging blocklist),
  and the two red herrings: `DevToolsActivePort`, and `claude mcp list` showing
  green for browser MCPs that are not actually driving anything
- `docs/methods/scrape-fanout.md` — scaling a scrape past one agent: N scanners
  on disjoint query slices, each appending JSONL to its own file, a local page
  polling `data.json` so rows appear live instead of arriving as a final report

### `zsh-keybindings`
Fix Option+Left / Option+Right in zsh so they jump word-by-word (matching Claude Code, browsers, and every native macOS text field). Without this you get garbage like `;3C;3D` in your prompt.
- `shell/option-arrow.zsh` — drop-in `bindkey` rules; `source` from `~/.zshrc`
- `docs/methods/zsh-keybindings.md` — explainer with debugging tips for non-standard terminals

### `serveoptions`
Make a visual/UX decision by *seeing* it. Generates N meaningfully-distinct variations of a UI feature, drops a floating dev-only selector pill that cycles them via a `?option=N` URL param, and serves locally so you pick the winner in the browser. After you choose, the selector and losing options are stripped, leaving only the chosen implementation.
- `.claude/skills/serveoptions/SKILL.md` — the workflow (build options → wire selector → serve → keep the winner)

### `godot`
Verify a Godot 4.x change by *seeing* it, plus the co-op + dedicated-server lessons that cost real debugging time. Godot's `--headless` mode runs a dummy `DisplayServer` (no window) but still renders internally, so you can capture the viewport to a PNG from a headless boot, on CI, a VM, or a remote shell where an OS screen-grab is blocked.
- `.claude/skills/godot-shots/SKILL.md` — the agent workflow and the capture pattern that actually produces a clean frame (settle N process frames so GI/fog/shadows finish, `await RenderingServer.frame_post_draw`, then `get_viewport().get_texture().get_image().save_png()`)
- `scripts/godot-shot/dev_shots.gd` — drop-in autoload: parses `--shot <name>`, runs your registered scene setup, captures, quits
- `scripts/godot-shot/godot-shot.sh` / `.ps1` — wrapper that finds the Godot binary, rebuilds the class-name cache (`--import`, else a fresh checkout dies with "Identifier not declared"), runs the shot, and copies PNGs to `./shots/`
- `docs/methods/godot-coop.md` — the gotchas: bump `PROTOCOL_VERSION` when the `@rpc` surface on an always-present node changes (the checksum-mismatch trap), `set_multiplayer_authority` after `add_child`, `call_local` reliable RPCs for shared state, headless still needs `libX11`/`libGL` linked, mount a volume for `user://`, `HeightMapShape3D` over `ConcavePolygonShape3D` for terrain, MultiMesh-batch repeated props

### `prose-voice`
Kill the tells that make writing read as AI-generated. The giveaway is sentence *shapes* (antithesis, aphorisms, rhetorical-question reveals, em-dash asides), not vocabulary, so banning hype words alone never fixes it. Drops a banned-constructions checklist plus a scanner that flags the mechanical tells and fails non-zero, so it slots into pre-commit or CI.
- `docs/methods/writing-voice.md` — the checklist, with before/after rewrites, and the flat-technical default register
- `scripts/prose-scan.mjs` — dependency-free Node scanner: `node scripts/prose-scan.mjs content/**/*.md`

### `moving-main`
For repos where several agents each work in their own worktree and open their own PRs, so the base branch moves while you wait on CI. Most of the lost time there is not merge conflicts, it is trusting a signal computed against a base that no longer exists: a `push` run tests the workflow on your branch while a `pull_request` run tests the workflow from your head merged into the base, so one SHA can produce two runs that disagree. Covers that, plus stale per-worktree asset caches that fail tests which are fine, flaky-or-real triage, working out whether CI actually gates the test a PR adds (hardcoded suite list or auto-discovery, which fail in opposite directions), and the fact that `gh pr merge --delete-branch` can print a git error after the merge already landed.
- `docs/methods/moving-main.md` — the five failure modes with the command that catches each, and cleanup that verifies the merge and the branch deletion separately from the exit code
- `scripts/merge-when-green.sh` — polls the checks and squash-merges only if every one succeeded, re-read at merge time; refuses on failure and points at the run-event comparison first
- `.claude/skills/merge-when-green/SKILL.md` — the agent-facing procedure: scope the conflict, re-import after rebase, judge the red check before debugging it

### `handoff-commands`
When the agent can't run a command itself (a permission classifier denied it, it needs `sudo`) and asks the user to run it with `! <command>`, a long one-liner breaks: the terminal wraps the paste, so a `cd` path splits mid-word and an `&&` lands at the start of a line (`parse error near '&&'`). Write a short script instead and ask for `! bash ~/<task>.sh`.
- `docs/methods/handoff-commands.md`: the rule (`set -euo pipefail`, a comment saying what it does, a verification step at the end, nothing typed past about 60 characters) with a before/after example

### `result-tabs`
An agent told to close the browser tabs it opened also closes the page the task was for: the listing it recommended, the doc it found, the form the user has to finish. Only close a tab if the user is not obviously going to look at it or buy from it: keep those open (OpenCode Browse: `tabs new` with `keepOpen: true`) with their URL, and close scratch searches and intermediate pages.
- `docs/methods/result-tabs.md`: which tabs to keep (anything the user will obviously look at or buy from) and which to close, surviving the idle cleanup, and the end-of-task checklist

### `llm-bench`
Benchmarking local models across runtimes (llama.cpp, MLX) and against older runs goes wrong in quiet ways: a context size copied from an older model's run cuts a long-context model off mid-session, a server that sends no timings leaves rows with no speed, and a new runtime can run the same weights with thinking switched off.
- `docs/methods/llm-bench.md`: context from the model under test, speed measured on the client on every row, what to check in a new runtime's first rows (mlx-vlm: readiness, the `model` field, `--enable-thinking`), colima's home-only mounts, replacing a running driver script with `mv`, swap checked before and per row, running competitors with their own recommended settings, checking "lossless" speculative claims against the engine's own greedy, holding a shared GPU lock only for GPU work, pinned public prompt sets, and the basics (storage speed, heat inside the work, an early quality test) before small optimizations, a plan for every compute unit
- `scripts/llm_preflight.py`: two real chats against the server before a run; fails if speed, thinking, prefix caching or context are not what you asked for
- `scripts/machine_state.py`: samples load, memory, swap, GPU %, disk, thermal and top processes during a run and summarises the foreign load a result has to be read with
- `scripts/llm-ready.sh`: waits for a real one-token chat to succeed, then prints whether the server reports timings and whether the model reasoned

### `worktree-hygiene`
Coding agents make a worktree and branch per idea and never remove them (one repo reached 998 worktrees and 954 local-only branches), and nothing marks which are experiments, so cleanup can't tell a dead end from the only copy of real work. The convention marks them at creation: a detached worktree or an `exp/<agent>/<name>` branch, under a gitignored `.scratch/`, with the result written to a committed `docs/experiments.md` before removal. Real work is a normal branch that gets pushed.
- `docs/methods/worktree-hygiene.md`: the convention, the gc's checks, migrating a repo that predates it, and gotchas (`git status` resets the idle clock unless `GIT_OPTIONAL_LOCKS=0`, a rebase in progress is detached too, ignored files go with the worktree, an agent cannot delete the checkout its session is in)
- `scripts/wt-gc.sh`: dry run by default; removes detached or `exp/*` worktrees that are idle for `--hours`, clean, unlocked and have no process cwd inside, after tagging (`exp-archive/*`) or bundling any commit no surviving ref reaches; then archives and deletes idle `exp/*` branches. Bash 3.2-safe
- `docs/methods/worktree-hygiene-agents.md`: the short block to paste into `AGENTS.md`
- `docs/experiments.md`: the results file, with the entry format

### `waiter-loops`
Agents wait on long jobs with `until <check>; do sleep N; done`, often over ssh on another machine, and the loop outlives the agent. Some can never end on their own: a `pgrep -f "<pattern>"` check matches the waiter's own command line (always on Linux; on macOS when two loops share the pattern), or the file it waits on is never written. The method gives every wait a deadline and a pid to watch; the sweep finds the ones already left behind.
- `docs/methods/waiter-loops.md`: why waiters get orphaned, the rules (deadline, pid file or `[b]racketed` pattern, fail fast when the job is gone, prefer the harness's background tools), and the sweep's flags
- `scripts/waiter-sweep.sh`: lists `sh/bash/zsh -c` wait loops older than `--min` minutes on local or ssh hosts, flags `SELF` (pgrep pattern matches a waiter), `STALE` (files it names missing or idle) and `no-deadline`; dry run unless `--kill`, which only SIGTERMs `SELF` or `STALE` loops; skips `while true` supervisors
- `docs/methods/waiter-loops-agents.md`: the short block to paste into `AGENTS.md`

### `shared-box-oom`
Several coding agents on one shared Windows/WSL GPU box each start their own heavy jobs (renders, segmentation, 3D reconstruction, fitting) in parallel. System RAM runs out, not VRAM, and inside WSL2 the guest OOM takes down the whole VM: every `wsl` call returns `Wsl/Service/E_UNEXPECTED`, and every job and tmux session is lost. The VM died, not just the job, because with systemd in WSL every process started from `wsl.exe` or tmux sits in `init.scope`, and systemd's default `OOMPolicy=stop` fails that whole unit on one OOM kill, tearing down every session and WSL's plumbing. An advisory GPU lock did not prevent it either: not every agent used it and CPU-only jobs never touched it. The fix is `OOMPolicy=continue`, one enforced lock for every heavy job, a memory cap per job, an OOM guard that acts before the kernel does, and a watchdog that restarts WSL if it dies anyway.
- `scripts/heavy`: run a job under a machine-wide `flock` (queue, or refuse with `--no-wait`), after a free-RAM gate, inside a `systemd-run --user --scope` with `MemoryMax` and no swap; checks the cap is really enforced and falls back to `prlimit --as`; `heavy status` shows the holder, free RAM, cap and OOM guard. Configured through `HEAVY_*` env vars
- `docs/methods/shared-box-oom.md`: the incident, the nine-point fix (OOM policy, lock, cap, earlyoom, `.wslconfig` sizing and the vhdx-on-C: trap, free-RAM gate, detached checkpointed stages, recovery, the agent rule), settings and gotchas (`init.scope` OOM kills and how to find them in the journal, snap apps escaping the cap, the job inherits the lock fd, `/tmp` and `protected_regular` with several users, Windows-side jobs bypass the lock)
- `docs/methods/shared-box-oom-agents.md`: the short block to paste into `AGENTS.md`
- `scripts/wsl-recover.ps1`: elevated host script for a wedged VM: `wsl --shutdown`, kill leftover WSL processes, `Restart-Service WslService`, check C: free space, verify with a real command
- `scripts/wsl-systemd/`: `oom-policy.conf` (`DefaultOOMPolicy=continue`), `init.scope-oom-policy.conf` (`OOMPolicy=continue` drop-in) and `install.sh`, which installs both, turns on the persistent journal and verifies after `wsl --shutdown`
- `scripts/wsl-watchdog.ps1`: `-Install` registers a scheduled task that runs `wsl -e true` every minute and runs `wsl-recover.ps1` after 2 failures in a row
- `scripts/wslconfig.example`: `memory=` about 70% of host RAM, 8-16 GB swap, `autoMemoryReclaim=gradual`, and the `wsl.conf` line that enables systemd

### `ai-asset-pipeline`
The method for turning generative AI into real, rigged 3D game assets, worked out building photoreal game cars with about 10 agents and generalized to any hard-surface asset. An image model makes the design seed and 8 anchor views (glass in opaque matte green film), optional video clips are pinned between adjacent anchors, the frames are fitted to a mesh behind numeric gates, and the fit is then the target shape for a rebuild as a constructed asset (fair surfaces, 3-5 mm shut lines, real hinges, flush lamps, real interior, one texture set), never the asset itself. Each gotcha names the failure that taught it.
- `docs/methods/ai-asset-pipeline.md`: seed prompting (intent not items, replace every brand, minimal edits), anchor views, pinned video and drift checks, the fit stages (BiRefNet masks, VGGT cameras, symmetry fit, normal refit) with silhouette, ends and dims gates, rebuild rules, rig clearances through full travel, the QA row table and three.js viewer, compute (heavy-job lock, timeouts, rented GPU lanes with idle auto-destroy) and multi-agent orchestration
- `docs/methods/ai-asset-pipeline-agents.md`: the short block to paste into `AGENTS.md`
- `docs/methods/ai-asset-pipeline-checklist.md`: per-asset checklist from kickoff to handoff

### `commit-as-you-build`
About 10 agents built a multi-stage asset pipeline over several days, and all of its tooling (161 files: driver, stages, QA gate, a three.js viewer, cloud GPU lane scripts, status logs) sat untracked in a worktree under the gitignored `.scratch/`. One cleanup sweep would have deleted it. Nobody committed because "commit only when asked" was read as "never", the `.scratch/` location made it feel disposable, no agent owned commits, and the tools grew as one-off scripts. The rule: reusable workflows are designed reusable from the start and always committed.
- `docs/methods/commit-as-you-build.md`: the rule and the failure, telling a tool from an output, where each lives (tools committed, outputs in `.scratch/`, needed-later data in the repo or on shared storage with a pointer), per-step commit cadence for multi-agent work, an orchestrator kickoff checklist, the periodic audit and gotchas
- `docs/methods/commit-as-you-build-agents.md`: the short block to paste into `AGENTS.md`
- `scripts/untracked-tools-audit.sh`: lists source-like files that are neither tracked nor ignored in the main worktree and every linked worktree (including ones under `.scratch/`); `--ignored` also finds scripts hidden in ignored folders, `--unpushed` flags worktrees with commits on no remote. Exits 1 on findings, for hooks and cron. Read-only, bash 3.2-safe

### `research-method`
How a small lab, or one person with agents, gets from a question to a claim that holds up. Agents start fresh every session, so an idea already rejected gets retried unless the reject is written down; a decision rule picked after the results can make any result look like an effect; a headline from one run per cell can be a tie within noise. The method fixes the order: search the log, write the question, check prior work in writing, preregister, gate on correctness, then intervals and replication before anything is public. Related: `llm-bench` for benchmark runs, `claims-and-docs` for publishing numbers, `prose-voice` for the writing.
- `docs/methods/research-method.md`: log search, the question, the prior-work check (and what it did not cover), what a preregistration fixes, controls and correctness gates, the three-part bar for a research claim and the lower one for benchmarks, exploration vs result labels, negative results, journal and record keeping, checker, outside and fact-check reviews, the private lab vs public outlet split, re-ordering the queue after every result
- `docs/methods/research-method-agents.md`: the short block to paste into `AGENTS.md`
- `docs/templates/`: `LOG.md`, `experiment-README.md` (question, prior art, prereg, method, result, verdict, shipped), `PRIOR_WORK.md`, `PREREG.md` (arms, split, metrics, power, decision rules, stopping rules, negative outcomes, amendments), `review-checklist.md` (experiment, result, checker, page fact-check, outside review)
- `scripts/privacy-scan.mjs`: scans files or directories for private IPs, home paths, emails, LAN and tailnet hostnames, MAC addresses and a private terms list you keep outside the public repo; exits 1 on findings. No dependencies

### `claims-and-docs`
How a project states its numbers so a skeptical reader can trace each one to a run, rebuild it and find the comparison fair, and how its docs are laid out so that reader gets that far. The failures behind it: numbers that had to be withdrawn because their inputs came from private text nobody could rebuild; a claim that named the chip but not its core counts or memory bandwidth; a headline that put an accelerated mode against competitors with acceleration off, one run per cell; and docs an outside reader dismissed as filler before opening the code (over budget, clock times, stale constants). Related: `llm-bench`, `research-method`, `prose-voice`.
- `docs/methods/claims-and-docs.md`: the trail from sentence to row to script, naming the machine completely, like-with-like comparisons, correctness claims, docs layout and budgets, outward copy (no hype, no unprovable "first", short posts with the detail linked), review before publishing, CI gates
- `docs/methods/claims-and-docs-agents.md`: the short block to paste into `AGENTS.md`
- `docs/templates/project-README.md`, `docs/templates/benchmarks.md`: skeletons with the machine and software tables built in
- `scripts/docs-check.mjs`: size budgets, dead relative links and inline-code paths (errors); clock times, dates in prose, agent chatter, "was not recorded", superlatives and exclamation marks (warnings, or errors with `--strict`); skips `docs/templates/` and `docs/methods/` by default. No dependencies

### `memory-paths`

"Memory is the limit" usually means one path to memory was measured. Accelerators have others, such as a copy engine into on-chip memory that can be twice as fast as plain loads.

- `docs/methods/memory-paths.md`: the check (bytes per step, every path listed, published numbers kept apart from your own, each path measured with the real arithmetic running), what goes wrong with copy engines, and a block for AGENTS.md

### `touchid-secrets`
Give scripts and coding agents passwords without leaving them in env vars or `.env` files: the secret lives in the macOS keychain and every read needs a live fingerprint, so an agent can't take it silently. The obvious way to do this (a biometric access control on the keychain item) needs a restricted entitlement that a plain `swiftc` binary can't have: `errSecMissingEntitlement` (-34018), or SIGKILL at launch if you add the entitlement with ad-hoc signing. This gates the read with `LAContext` instead, which needs no entitlements.
- `scripts/tpkc/tpkc.swift`: `store` / `get` / `delete`; `get` requires Touch ID (device password fallback) and prints the secret to stdout; exit 2 on denial
- `scripts/tpkc/build.sh`: compiles it with `swiftc`
- `scripts/tpkc/store.sh`: the agent runs it and the user pastes the secret into a hidden-answer pop-up (no terminal step; agent shells have no stdin, so `read -s` dies silently); label passed as argv, Cancel stores nothing, bash 3.2-safe; then verifies with one Touch ID read
- `docs/methods/touchid-secrets.md`: the pattern, calling it from code, the three dead ends with their exact errors, and what it does and does not protect against
- `.claude/skills/touchid-secrets/SKILL.md`: agent rules: warn before a prompt, one read per run, never print the secret, take a denial as no

### `landing-throughput`
A lead agent runs many helpers on one repository, and little lands. The limit is rarely the code: it's one busy machine, one lock, one broken CI worker or one unanswered question. The method measures where agent time goes, fixes the one bottleneck first, reorders the rest and measures again, without dropping checks.
- `docs/methods/landing-throughput.md`: the loop, the order of work, signs and their usual causes, rules for helpers, what the lead does, gotchas
- `docs/methods/landing-throughput-agents.md`: the short block to paste into `AGENTS.md`
- `scripts/agent-time.py`: reads Claude Code transcripts and prints hours per kind of work (builds, queues, CI, polling), plus the last step of every active agent. Python standard library only, kinds can be replaced with `--rules`
- `.claude/skills/unblock-landing/SKILL.md`: runs the loop when someone asks what the bottleneck is

### `agent-session-moves`
A coding agent runs out of its account's usage in the middle of a task, and another account has room. Moving it looks like one command, but helpers and background jobs die with the process, the new account stops at a trust prompt, and a leftover process writes to the same transcript.
- `docs/methods/agent-session-moves.md`: what to record before the move, the order of steps, what to check afterwards, gotchas
- `docs/methods/agent-session-moves-agents.md`: the short block to paste into `AGENTS.md`

### `false-green`
Checks that said "fine" while nothing was looked at: a glob error reported as clean, a backup whose checksums matched without the data in it, a restore test that passed on an empty server. Also the opposite, tests that go red without a fault.
- `docs/methods/false-green.md`: the cases with what to do instead, how to write a check that can't lie, flaky test causes
- `docs/methods/false-green-agents.md`: the short block to paste into `AGENTS.md`

### `link-previews`
Every public page ships a rich link-preview card (title, description, large image in iMessage, Slack, X, Facebook, LinkedIn), and a site isn't done until an unfurl check passes. Failures behind it: a new article that showed as a bare domain card, and links sent by an agent through AppleScript, which show in Messages as a bare link bubble with no title or image whatever the page's tags say.
- `docs/methods/link-previews.md`: the per-page tag set, image rules (1200x630, JPEG/PNG, under 1 MB, public, no redirects), per-page images rendered at build time with a site-wide fallback, gotchas (Cloudflare bot protection, tags set by JavaScript, relative image URLs, oversized images, slow first byte, per-UA pages, caches and how to re-scrape, the AppleScript send), and a block for `AGENTS.md`
- `scripts/unfurl-check.sh`: fetches each URL as facebookexternalhit, Twitterbot, Slackbot and the iMessage agent; checks status, challenge pages, time to first byte, the required tags in the raw HTML, and the og:image (absolute https, fetchable by each bot, image content type, size, 1200x630). PASS/WARN/FAIL per check, exits 1 on any failure. Needs curl and perl; bash 3.2-safe
- `.claude/skills/link-previews/SKILL.md`: when to run the check and how to read a bad card


### `imessage`

Send and read iMessages from an agent on a Mac, with the user's OK for each message. ASCII art stays aligned in the bubble at iPhone and Mac sizes.
- `scripts/imessage/send.sh`: send a text file's contents or a file (image, PDF) to a phone number or email via AppleScript
- `scripts/imessage/read.sh`: last n messages with a handle from `chat.db`, read-only, decoding `attributedBody` (newer messages have no `text`)
- `scripts/imessage/fit.swift`: re-space monospace art with mixed Unicode spaces measured in SF at 17 pt and 13 pt, warn past the iPhone width, write a preview PNG
- `docs/methods/imessage.md`: how each works, and the gotchas (links sent this way get a bare bubble with no card, Automation and Full Disk Access prompts, group chats)
- `.claude/skills/imessage/SKILL.md`: find a number, draft, confirm, send, read replies
### `focus-shift`
Text inputs must not move when they gain focus. A placeholder or text that jumps 1 to 3 px on click, or a field that grows by a pixel, is a common bug in chat composers and form fields, and it often shows only at some zooms or positions. Every text input gets the focus-shift check.
- `docs/methods/focus-shift.md`: causes and fixes by platform (AppKit field editor clip view rounded to device pixels at fractional scales and positions, SwiftUI placeholder overlays and focus strokes, CSS `:focus` rules that change the box, placeholder metrics, iOS Safari zoom under 16px, contenteditable placeholders, Android decoration boxes and label slots), the four-state check and its tolerance, and a block for `AGENTS.md`
- `scripts/focus-shift/FocusShiftCheck.swift`: AppKit/SwiftUI check for XCTest or swift-testing; renders the input unfocused empty, unfocused with text, focused with text and focused empty in an offscreen window at several zooms and sub-point offsets, at 4 pixels per point, diffs a styled render against a transparent-ink one, and compares ink centroids, ink height and frames
- `scripts/focus-shift/FieldEditorAlign.swift`: realigns the field editor's clip view with the cell's text origin while the text fits; measured results and limits in its header
- `scripts/focus-shift/focus-shift.mjs`: the same check for the web in Playwright, with clipped screenshots per state decoded in the page; inputs, textareas and contenteditable
- `scripts/focus-shift/focus-css-lint.mjs`: dependency-free lint for `:focus` rules and Tailwind `focus:` variants that change the box, and form-control font sizes under 16px
- `.claude/skills/focus-shift/SKILL.md`: when to add the check and how to read a failure

### `android-kernel-features`
When an Android device feature looks absent, the framework's verdict is not the kernel's. On a Lenovo tablet, `dumpsys power` reported `mDoubleTapWakeEnabled=false`, the vendor's `/proc/android_touch/` held only `self_test`, and a depth-limited `find` came back empty, all of which said double-tap-to-wake was impossible. It was not: `grep -i gesture /proc/kallsyms` showed the touch driver had full gesture-wake support compiled in and named the exact writable sysfs attribute, which an unrestricted `find /sys` then located eight levels deep. Writing `1` to it made the panel emit `KEY_WAKEUP`, which Android handles natively, so the framework config was never on the path.
- `docs/methods/android-kernel-features.md`: reading `_store` / `dev_attr_` / `_fops` symbols as node names, verifying with `getevent` rather than by eye, and the gotchas (Magisk `su -c` roots only the first command of a `;` chain, some sysfs reads hard-crash the device, sysfs resets every boot, wireless adb returns on a new random port that `adb mdns services` finds)
- `scripts/android-probe-feature.sh`: `./android-probe-feature.sh <keyword>` dumps matching kernel symbols, the writable attrs they imply, every matching `/sys` and `/proc` node, and each one's perms and value, with timeouts so a hostile node cannot hang the shell
### `cable-trace`
Find which loose closet cable goes to which wall jack without a tone tracer: put a computer on each end and watch for Ethernet carrier. Link comes up only when both ends have a live PHY, so it needs no DHCP or router.
- `scripts/linkwatch.sh` — fullscreen LINK / no-link per wired interface with speed and a change log; Linux and macOS (bash 3.2), skips macOS virtual ports
- `docs/methods/cable-trace.md` — the procedure, proving the adapter first, and the `pkill -f` self-match gotcha when stopping it over ssh

## Philosophy

Scaffold, don't depend. Half of this is bash + Markdown — that has to live in your repo anyway. The Node/Playwright pieces you'll want to customize. Owning the files makes both natural.

## License

MIT
