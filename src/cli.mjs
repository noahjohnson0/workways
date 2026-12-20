import { readdir, mkdir, copyFile, stat, readFile, writeFile } from 'node:fs/promises';
import { existsSync } from 'node:fs';
import { join, relative, dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = dirname(fileURLToPath(import.meta.url));
const TEMPLATES = resolve(__dirname, '..', 'templates');

export const CLUSTERS = {
  'calibrated-gates': 'QA gates agents can trust: calibrate every row on a human-approved exemplar, pair gate pass with reviewer verdict, scripted feel suites in real-world bands, live tuning knobs, stalled-agent alerts.',
  method: 'Shipping methodology — atomic-PR, ephemeral worktree, manual-QA gate, PR screenshot rule.',
  'pr-screenshots': 'screenshot.sh (capture) + record-webm.mjs (headless Playwright video) + gh-attach (upload + PR body rewrite) + convention doc.',
  serveoptions: 'Make a visual decision by seeing it: N variations behind a ?option=N dev-only picker pill, served locally, pick the winner, strip the rest.',
  'rn-e2e': 'sim-lock + metro-lock + wdio harness for parallel React Native e2e across worktrees.',
  'zsh-keybindings': 'Option+Left/Right word-jump in zsh — kills the `;3C;3D` garbage in your prompt.',
  'browser-attach': 'Drive your real logged-in browser: OpenCode Browse by default (any agent, CLI + MCP), with the Claude-in-Chrome extension and CDP attach as fallbacks. Claude skill + per-site subskills (eBay, FB Marketplace) + scrape fan-out.',
  godot: 'Headless Godot 4.x verification: capture the viewport to a PNG from a no-window boot, plus a co-op + dedicated-server gotchas method.',
  'prose-voice': 'Kill the AI-voice tells in writing: a banned-constructions checklist plus a dependency-free scanner you can wire into pre-commit.',
  'android-kernel-features': 'Find Android device features the framework reports as unsupported: /proc/kallsyms names the hidden sysfs controls inside the driver, then verify at the input layer.',
  'cable-trace': 'Trace unlabeled in-wall Ethernet runs with two computers: a big live LINK/no-link display (Linux + macOS) and the procedure.',
  'moving-main': 'Land PRs when several agents merge into the same base at once: push-vs-pull_request CI divergence, stale worktree asset caches, flake triage, and a merge gate that re-checks at merge time.',
  'handoff-commands': 'When the user has to run a command for the agent, hand them a short script file, not a long one-liner that terminal wrapping breaks.',
  'llm-bench': 'Benchmark local LLM servers without lying to yourself: context from the model, speed measured on the client, machine state sampled during every run, a preflight that catches cache/thinking/context defaults, first-row checks for a new runtime (mlx-vlm gotchas), colima mounts, swap gate, fair competitor configs, lossless-claim checks, GPU lock discipline, pinned prompt sets.',
  'dark-default': 'Rendered output starts dark: HTML previews, reports and charts (SVG that follows prefers-color-scheme, dark first). Never a white background by default.',
  'agents-md': 'One instructions file: everything in AGENTS.md, CLAUDE.md a two-line @AGENTS.md stub. Template, migration steps, branch-conflict fix.',
  'waiter-loops': 'Wait on agent jobs without leaving shell loops behind: deadlines, pid files over pgrep -f (which can match the waiter itself), and a sweep that finds and kills orphaned waiters across ssh hosts.',
  'worktree-hygiene': 'Mark agent experiments as throwaway (detached or exp/<agent>/* worktrees under .scratch/, results in docs/experiments.md) and a dry-run-first gc that archives unpushed commits, then removes idle, clean, unbusy ones.',
  'shared-box-oom': 'Keep several agents from OOMing a shared Linux/WSL box: OOMPolicy=continue so one OOM kill does not take init.scope and the VM, a heavy wrapper (one flock for every heavy job, a free-RAM gate, a systemd-run MemoryMax cap), earlyoom, .wslconfig sizing, checkpointed stages, and a recovery script plus watchdog for a wedged WSL VM.',
  'commit-as-you-build': 'Reusable workflows are built reusable and committed from the start: tool vs output, where each lives, per-step commits for multi-agent work, a kickoff checklist, and an audit for untracked tools in every worktree (including ones under .scratch/).',
  'ai-asset-pipeline': 'Generative images to rigged, game-ready hard-surface assets: intent-prompted seed, 8 anchor views with opaque glass, pinned video, fit (BiRefNet, VGGT) with silhouette/ends/dims gates, rebuild as a constructed asset, rig swept through full travel, numeric QA gate and viewer, compute and multi-agent rules.',
  'research-method': 'Run experiments that hold up: log search first, written prior-work check, preregistration before runs, controls and correctness gates, intervals and replication before any public claim, exploration vs result labels, negative results, checker and outside reviews, a private lab vs public outlet split with a privacy scanner. Templates for each step.',
  'claims-and-docs': 'Numbers a reader can check: every number traced to a committed row, a script and pinned inputs, the machine named completely, fair like-with-like comparisons, exact correctness claims, a short README with detail in docs/, short posts with no incident logs, and a docs-check CI gate. AGENTS.md block and README/benchmarks templates.',
  'memory-paths': 'Before calling a kernel memory-bound: list every path from RAM to the arithmetic (plain loads, DMA into on-chip memory, other buffer types), measure each with the real work running, double-buffer the copies.',
  'link-previews': 'Every public page ships a rich link-preview card: per-page Open Graph and Twitter tags in the static HTML, a 1200x630 og:image, and an unfurl check (bot user agents, tags, image fetch, size and dimensions) that must pass before a site is done. Bot-protection, cache and AppleScript-send gotchas.',
  'imessage': 'Send and read iMessages from a Mac agent: AppleScript send script, a chat.db reader that decodes attributedBody, an ASCII-art fitter that keeps art aligned in proportional-font bubbles at iPhone and Mac sizes, and the gotchas (bare link bubbles, permissions, group chats).',
  'focus-shift': 'Text inputs must not move when focused: causes by platform (AppKit field editor rounding at fractional scales, SwiftUI placeholder overlays, CSS :focus box changes and iOS zoom, Android decoration boxes), a four-state ink-diff check for AppKit (Swift) and the web (Playwright), a :focus CSS/Tailwind lint, and a field editor alignment fix.',
  'touchid-secrets': 'Passwords and keys for scripts and agents in the macOS keychain, released only after a live Touch ID check. Entitlement-free Swift helper + store script + agent skill.',
  'landing-throughput': 'Keep many parallel agents landing instead of waiting: measure where agent time goes from transcripts, fix the one bottleneck first, reorder the rest, landing rules for helpers, and limits that hurry does not change.',
  'agent-session-moves': 'Move a running coding-agent session to another account without losing helpers, background jobs or drafts, and without two processes on one transcript.',
  'result-tabs': 'Agents driving a real browser close a tab only if the user is not obviously going to look at it or buy from it; keep listings, products, carts, results and docs open with their URL. Overrides a generic close-your-tabs rule.',
  'false-green': 'Checks that pass without checking anything: real cases, how to write a check that cannot lie, and tests that go red without a fault.',
};

export function list() {
  for (const [name, desc] of Object.entries(CLUSTERS)) {
    process.stdout.write(`  ${name.padEnd(16)} ${desc}\n`);
  }
}

function parseArgs(argv) {
  const opts = { dest: process.cwd(), force: false, dryRun: false, all: false, clusters: [] };
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (a === '--dest') opts.dest = resolve(argv[++i]);
    else if (a === '--force') opts.force = true;
    else if (a === '--dry-run') opts.dryRun = true;
    else if (a === '--all') opts.all = true;
    else if (a.startsWith('--')) throw new Error(`unknown flag: ${a}`);
    else opts.clusters.push(a);
  }
  return opts;
}

async function walk(dir) {
  const out = [];
  for (const entry of await readdir(dir, { withFileTypes: true })) {
    const p = join(dir, entry.name);
    if (entry.isDirectory()) out.push(...(await walk(p)));
    else out.push(p);
  }
  return out;
}

export async function add(argv) {
  const opts = parseArgs(argv);
  const targets = opts.all ? Object.keys(CLUSTERS) : opts.clusters;
  if (targets.length === 0) throw new Error('specify a cluster (or --all). Run `workways list` to see options.');
  for (const c of targets) {
    if (!CLUSTERS[c]) throw new Error(`unknown cluster: ${c}`);
  }

  for (const cluster of targets) {
    const src = join(TEMPLATES, cluster);
    if (!existsSync(src)) throw new Error(`template missing on disk: ${src}`);
    const files = await walk(src);
    process.stdout.write(`\n[${cluster}] ${files.length} file(s) → ${opts.dest}\n`);
    for (const file of files) {
      const rel = relative(src, file);
      const dest = join(opts.dest, rel);
      const exists = existsSync(dest);
      if (exists && !opts.force) {
        process.stdout.write(`  skip   ${rel} (exists; use --force)\n`);
        continue;
      }
      process.stdout.write(`  ${opts.dryRun ? 'plan ' : 'write'}  ${rel}\n`);
      if (!opts.dryRun) {
        await mkdir(dirname(dest), { recursive: true });
        await copyFile(file, dest);
      }
    }
  }
}
