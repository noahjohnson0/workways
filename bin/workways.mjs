#!/usr/bin/env node
import { add, list } from '../src/cli.mjs';

const [, , cmd, ...rest] = process.argv;

const usage = `workways — scaffold reusable workflows into your repo

Usage:
  workways list                       List available clusters
  workways add <cluster> [cluster...] Copy a cluster into the current repo
  workways add --all                  Copy all clusters

Clusters:
  calibrated-gates  Calibrate QA gates on approved exemplars; feel suites; live knobs
  method            Shipping methodology (atomic-PR, worktree, manual-QA, screenshots)
  pr-screenshots    screenshot.sh + gh-attach + convention doc
  rn-e2e            sim-lock + metro-lock + wdio harness for parallel RN e2e
  moving-main       Merge safely onto a base other agents are moving under you
  handoff-commands  Hand the user a script file, not a wrapped one-liner
  dark-default      Previews, reports and charts start dark; light only on request
  agents-md         AGENTS.md holds the rules; CLAUDE.md is an @AGENTS.md stub
  llm-bench         Local LLM benchmarks: native context, client-side speed, runtime checks
  memory-paths      Measure every path to memory before calling a kernel memory-bound
  touchid-secrets   Keychain secrets for scripts/agents, Touch ID on every read
  shared-box-oom   One capped heavy job at a time on a shared WSL/GPU box
  waiter-loops     Wait loops with deadlines + a sweep for orphaned waiters on ssh hosts
  worktree-hygiene  Throwaway experiment worktrees + a gc that archives, then removes
  android-kernel-features  Dig a "missing" Android feature out of the kernel via kallsyms
  browser-attach    Drive your real browser: OpenCode Browse, or fallbacks
  ai-asset-pipeline  Image model to rigged 3D game asset: views, fit, rebuild, rig, QA
  commit-as-you-build  Commit tools as you build them; audit untracked tools in all worktrees
  research-method   Question, prior work, prereg, controls, CIs, replication, privacy scan
  link-previews     Rich link cards on every public page + an unfurl check
  landing-throughput  Find and fix what keeps parallel agents from landing + a time report from transcripts
  agent-session-moves Move a running agent session to another account, with nothing lost or doubled
  result-tabs       Close a tab only if the user won't obviously look at or buy from it
  false-green       Checks that pass without checking, and tests that fail without a fault
  claims-and-docs   Traceable numbers, full machine specs, fair comparisons, short docs
  imessage          Send/read iMessages from a Mac + aligned ASCII art in bubbles
  focus-shift       Text inputs must not move on focus: causes + a rendered check

Run "workways list" for the full, live set.

Options:
  --dest <dir>      Destination root (default: cwd)
  --force           Overwrite existing files
  --dry-run         Print what would be written without writing
`;

try {
  if (!cmd || cmd === 'help' || cmd === '--help' || cmd === '-h') {
    process.stdout.write(usage);
    process.exit(0);
  }
  if (cmd === 'list') {
    list();
    process.exit(0);
  }
  if (cmd === 'add') {
    await add(rest);
    process.exit(0);
  }
  process.stderr.write(`unknown command: ${cmd}\n\n${usage}`);
  process.exit(2);
} catch (err) {
  process.stderr.write(`error: ${err.message}\n`);
  process.exit(1);
}
