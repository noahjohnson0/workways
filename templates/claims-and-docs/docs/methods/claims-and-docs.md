# Claims and docs: numbers a reader can check

How a project states what it does and how fast it does it, so that a skeptical reader can trace every number to a
run, rebuild it, and find the comparison fair. Also how its docs are laid out so that reader gets that far: a
short README, the detail in `docs/`, and posts that link to the detail instead of retelling it.

Related clusters: `llm-bench` (running the benchmarks: machine state, preflight, competitor settings, lossless
checks), `research-method` (how a result earns the right to be a claim), `prose-voice` (the voice and the
scanner for AI-voice tells).

`scripts/docs-check.mjs` checks the mechanical rules below (size budgets, dead links and paths, clock times,
agent chatter, unproven superlatives). Templates: `docs/templates/project-README.md` and
`docs/templates/benchmarks.md`.

## 1. Every number has a trail

A number in a README, a doc, a site page or a post traces down a chain, and every link of the chain is in the
repo:

    sentence -> doc table -> data row (committed JSONL) -> run record (machine state, config, commit) -> script

- Every number in a result table is a row in a committed data file, and the doc says which file and which rows.
- A script in the repo rebuilds the tables and charts from the rows. Nobody types a published number by hand.
- Every script behind a published number is in the repo and runs without private hosts or paths (turn them into
  parameters). If a script can't be published, its numbers aren't either.
- The inputs must be rebuildable too: prompts, datasets and weights pinned by URL or revision and hash. If they
  can't be rebuilt (made from text that is not public, overwritten later, made at a commit nobody recorded), take
  the numbers out and rerun on pinned inputs. Failure: published numbers from two machines had to be withdrawn
  because their prompt files came from private text and some had been overwritten, so nobody could reproduce them.
- The rule that picks a cell's number (median of repeats, last clean attempt, fastest configuration) is written
  once in the doc, the code does exactly that, and it is the same for every system compared.
- Outward copy (a site, a post, release notes) quotes only numbers that are already in the README or `docs/`, and
  names the machine next to each one. A number that exists only in a post has no trail.

## 2. Name the machine completely

A chip or product name is not a machine. The same name ships with different core counts, memory sizes and memory
bandwidth, and each of them moves the result. Every number names, read from the machine and never from memory:

- product model and identifier;
- CPU with core counts by type (performance and efficiency), GPU with its core count;
- memory size and rated memory bandwidth;
- storage, when the workload reads from disk;
- OS version, and every system limit you changed (GPU memory limit, power mode, governor);
- power source for a laptop.

And the software: each system's version or commit, the exact weights or dataset (file, revision, hash), and every
flag that was set. `llm-bench` section 4 has the commands for macOS and a sampler that writes them into every run.

Failure: a benchmark claim named the chip but not its GPU core count or memory bandwidth. The same chip name ships
in configurations that differ in both, so readers could not tell which one the number applied to.

## 3. Comparisons stay fair

- **Like with like.** Compare the same kind of mode: plain against plain, accelerated against accelerated. Show
  every competitor's fastest mode, lossy ones included, with a column for how far its output is from its own
  plain output (agreement, or divergence against a reference). Don't move a faster competitor into a separate
  table because of a rule you chose.
- **Lead with what you actually win on.** If the result is a tie within noise, the headline says so.
- **Same clock, same place.** Time every system the same way (the same client for every server, or the in-process
  clock for every engine), never yours in-process against theirs over the network.
- **Repeats.** At least 3 interleaved repeats per cell, in rotated order, on the same machine and day. Publish the
  median and the spread. A single run is labelled N=1 with the measured run-to-run spread.
- **Same warm-up and cache handling** for every system. No cache clear or cold start inside one system's timed
  region that another skips.
- **Disclose trades.** Any default that buys speed with another resource (a busy-waiting core, a raised memory
  limit, more power) is disclosed next to the table it helps. Report energy per unit of work where you can.
- **Different inputs are stated.** If two systems run different weight files or quantizations, the table says so
  and gives the size and bits per weight of each.
- Run competitors with their own recommended settings (`llm-bench` section 10), and have someone who would take
  the competitor's side review the method before publishing.

Failure: a headline table put a project's accelerated mode against competitors with acceleration off, moved the
competitors' faster accelerated numbers to a separate table, ran one repeat per cell, and timed the project hours
after the others. Plain against plain, the result was a tie within a few percent either way.

## 4. Correctness claims say exactly what was checked

- Name the reference (implementation and version), what was compared (which layers, how many prompts, how many
  tokens), what was not compared, and the tolerance.
- Measure the reference's own noise first. Two code paths of the same reference can differ from each other more
  than you differ from either; a gap smaller than that is not evidence of a bug.
- "Exact", "lossless", "identical" each mean one thing per project. If a word covers two properties (identical to
  the plain path, and invariant to batch or chunk size), define both once and give them different words.
- A reference run states its mode explicitly and asserts it in its output.
- Every bug fix comes with a test that fails before the fix.

## 5. Docs layout

- **README, 3 to 4 KB.** One paragraph on what it is and who it is for; features, each linking to the doc that
  backs it; one result table with the machine named; install; limits; links to the roadmap and license. The rest
  goes in `docs/`. Template: `docs/templates/project-README.md`.
- **`docs/`, 15 KB or less per file.** Typical set: `benchmarks.md` (method, machine, software and weights,
  commands with every flag, results, correctness; template `docs/templates/benchmarks.md`), `correctness.md`,
  `design.md`, and a protocol or API doc. When a doc goes over budget, cut it instead of adding a section.
  Row-level evidence goes in a data file the doc links to, not in a collapsed block.
- **Present tense, for a reader new to the repo.** No clock times, no "then we tried", no notes about other agents
  or sessions. History is in git. A result row may carry the date it was measured; the prose never narrates when
  things happened.
- **Missing data:** record it on the next run, or leave the number out. Don't pad a doc with "X was not recorded".
  If a published number has a known gap, the gap is part of the claim and sits next to it.
- **Experiments that lost:** delete the code, and leave a short paragraph with the measured reason in
  `design.md`. No dead build flags nobody builds.
- **Numbers match the code.** When you change a constant or a default, search the docs for the old value. Two docs
  that explain the same number give the same cause.

Failure: an outside reader judged a project's docs to be generated filler before opening any code. One doc was
several times the budget, half of it row tables; a method doc logged clock times and another agent's builds; the
design doc gave a constant the code had since changed; and two files blamed different causes for the same cost.

## 6. Outward copy: sites, posts, release notes

- Flat and technical. No hype words, no exclamation marks. Run the `prose-voice` scanner.
- No unprovable "first", "only" or "fastest". A superlative needs the table that shows it, with the machine and
  the full set of things compared; otherwise it goes. `docs-check.mjs` flags the common forms.
- Unreleased things say "coming soon" or "in development", with no download link and no performance numbers.
- Released downloads link a stable "latest" URL, not a versioned file that goes stale.
- **Posts are short and readable**, not lab notebooks: no dates or clock times in the text, no incident logs, no
  timeline of what broke. State what was found and what changed, and link the doc that has the full detail.
- Don't headline what a reader already expects. Headline what changes how someone would run or read the thing.

## 7. Review before publishing

- A person reads every changed doc before a release. An agent drafts docs; it doesn't publish them alone.
- An independent reader fact-checks a post or page against the primary sources before it goes up: wrong or
  unsupported sentences (with file:line), every number, filler headings, privacy, and anything today's changes made
  out of date. A common catch: the page credits a published tool with a behavior that only exists in an
  unpublished one.
- `research-method` has the outside-review procedure and a full checklist (`docs/templates/review-checklist.md`).

## 8. Enforce it in CI

Rules in prose decay across long sessions and many agents. Every rule a script can check is a CI gate:

- `node scripts/docs-check.mjs` on every pull request: size budgets, dead relative links, inline-code paths that
  don't exist, plus warnings for clock times, dates in prose, agent chatter, "was not recorded", superlatives and
  exclamation marks. `--strict` fails on warnings too.
- Also worth a gate: one version string across package metadata and `--version`; generated tables regenerate with
  no diff; every script a doc names exists.
- Never weaken a gate to make it pass (raise a budget, add an exception, skip a check). Fix the doc. Changing a gate
  is its own pull request, reviewed by a maintainer.

`docs-check.mjs` skips `docs/templates/` and `docs/methods/` by default (skeletons, and method docs that quote
the patterns on purpose); `--skip <dir>` adds more. It resolves inline-code paths from the repo root. A doc that names paths in another repository
should write them with that repository's name in front, or as a link, so they are not read as local paths.
