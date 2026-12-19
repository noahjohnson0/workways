# Research method: from a question to a public claim

How a small lab (or one person with agents) runs experiments so the results hold up: the question is written
first, prior work is checked and written down, the plan is fixed before any run, and nothing reaches a public page
until it has an interval and a replication. Every rule below came from a failure, and each section names it.

Related clusters: `llm-bench` (machine state, preflight and fair runtime settings for LLM benchmarks),
`claims-and-docs` (how numbers are stated and traced once they are published), `prose-voice` (the writing voice
of every page).

Templates for every step are in `docs/templates/`: `LOG.md`, `experiment-README.md`, `PRIOR_WORK.md`,
`PREREG.md`, `review-checklist.md`. `scripts/privacy-scan.mjs` is the guard between the private lab and the
public outlet.

## 1. Search your own log before anything else

Before starting, search the lab's `LOG.md` and `experiments/` for the idea. If it was tried, read its verdict and
write down what you will do differently. An idea retried the same way is a wasted week.

- `LOG.md`: one line per experiment, newest first: date, slug, one-line verdict. Nothing else.
- `experiments/<yyyy-mm-dd>-<slug>/README.md`: one directory per experiment (template:
  `docs/templates/experiment-README.md`). Prototype code lives next to it and never has to be production quality.
- Why: agents start fresh every session. A reject that lives only in a chat transcript does not exist for the
  next one.

## 2. The question comes first

Write one or two sentences: what you want to know or improve, on what, measured how. "Make X faster" is not a
question. "Does caching the compiled query plan cut p95 latency on the report endpoint by at least 20%, with
identical results and no change to the write path?" is one. Write the starting gap with its source, so the result has something to be
compared with.

## 3. Prior work, written down

Before any code, search for what others published or shipped, and write it into `PRIOR_WORK.md` (template in
`docs/templates/`). Per item:

- what it measured, on what model or scale, on what hardware;
- whether code and data are public, and under what license;
- how much of it you read (full text, or abstract only; numbers from an abstract are the authors' claims, not
  checked);
- how your work differs from it.

Then write what the search did **not** cover (venues, languages, date range, closed products). A prior-work file
that claims completeness is wrong; one that names its gaps can be extended.

Two consequences:
- If the search finds your idea done, the work becomes a replication or a benchmark, not a research claim. Decide
  that now, not after the results.
- If the search finds nothing, the artifact itself (an environment, a dataset, a harness) may be part of a future
  claim. Don't publish it before the claim is ready, or you give the novelty away.

## 4. Preregister before the first run

`PREREG.md` (template in `docs/templates/`) is written and committed before any result exists. It fixes:

- **Question and primary claim.** One measured quantity is the headline, whatever its sign.
- **Arms.** Every condition, all under the same harness, prompts, limits and sampling. Matched compute between
  trained arms (same episode or token budget), with the matching rule written down.
- **Held-out set.** Chosen before any tuning, and no parameter is picked on it. Tune on a separate set and say which.
- **Metric and unit of resampling.** What one observation is (a task, a family of tasks, a seed), how intervals are
  computed (for example a 95% percentile bootstrap over task families), and the n behind every number.
- **Confirmatory family.** The few comparisons that carry the claim, with a multiplicity correction. Everything
  else is labelled exploratory.
- **Power.** For the planned n, the smallest effect you can detect with about 80% power. If that effect is larger
  than any useful one, change the design now.
- **Hypotheses and decision rules.** What result supports each hypothesis, as an interval rule, not a feeling.
- **Prior expectation.** What you think will happen, written so it can be wrong.
- **Stopping rules.** Budget, wall clock, memory ceiling, divergence, no improvement on validation for k checks. No
  extending a run after seeing held-out results: a longer run is a new experiment.
- **What counts as a negative result**, listed in advance (see section 8).
- **Threats to validity** and what is released with the write-up.

Changes after the first held-out evaluation are dated amendments at the bottom. The text above them is never
edited. A small experiment gets a short PREREG (question, method, expectation, stop rules), but it still gets one.

Why: a rule chosen after the results can always be chosen to make them look like an effect. With the rule fixed
first, a reader can check that the analysis is the one that was planned.

## 5. Controls and correctness gates

- **Same harness for every arm.** Different prompts, token limits or retry rules between arms are a second
  variable.
- **The baseline must really be the baseline.** A reference run states its mode explicitly (feature off, not
  "default") and asserts it in its result. Failure: a "plain" reference run picked up an auto-discovered
  accelerator, so the check compared the fast mode against itself and passed.
- **Correctness before speed.** A faster variant is gated on a correctness check fixed in advance: bit-identical
  output where that is the claim, or a bound on divergence (agreement rate, KL against a reference) where it is
  not. Measure the reference's own noise first: two code paths of the reference can differ from each other more
  than you differ from either.
- **Evaluators are adversarial targets.** Any checker or grader that produces a reported number is reviewed by
  someone other than its author, who assumes the system under test will find every shortcut (section 10, and
  `docs/templates/review-checklist.md` part C).
- **Regression checks.** A change that helps the target can hurt something else. Fix a small regression suite and
  its threshold in the PREREG, and report a flagged regression next to the gain, in the same row.
- **Measurement tools fail closed.** A probe that returns nothing marks the row contended or invalid; a missing
  reading never counts as a clean one.

## 6. Intervals and replication before any public claim

A research claim needs all three of these before any number from it is public:

1. **Prior work written down** (section 3), including what the search did not cover.
2. **A real effect**: a 95% interval that excludes zero, on a measure fixed before the runs. A null counts only
   when its interval is narrow enough to rule out a useful effect. Otherwise it is "not detectable at this sample
   size", never "no effect".
3. **Replicated**: a second seed set and a second model, scale or machine. Replications are reported separately,
   never pooled into the first result.

For practical benchmark numbers (which runtime is faster here, which setting is best), the bar is lower but still
fixed: at least 3 interleaved repeats per cell, median and spread published, and "too close to call" when the
intervals overlap. A single run is labelled N=1 with the measured run-to-run spread.

Failure: a headline speedup came from one run per cell, with the other engines measured hours earlier and in a
different mode. Compared like with like, the result was a tie within a few percent either way.

## 7. Label exploration and results

Every number carries its status where it is shown:

- `exploration (harness changing)`: the code, prompts or settings are still moving. Fine to show inside the lab.
- `development, n = k`: too few seeds or repeats for a table. Never in a publication table.
- `final pass`: the preregistered run, frozen harness, full n.

Never a bare winner from one trial. Don't headline what a reader already expects (a newer model beats an older
one); headline what changes how someone would run or read the thing.

## 8. Negative results are results

The experiment README ends with a **Verdict**: adopt, reject or park, and why. For a reject, write what would have
to change to try again. Negative outcomes get the same prominence as positive ones:

- the effect is not detectable (including for lack of power);
- the gain appears on seen data and not on held-out data;
- a simpler method matches the complex one at equal budget;
- the training signal rises while validation does not (overfitting or reward hacking);
- a regression or safety flag;
- the run could not finish within its limits.

A negative primary result does not change the split, metrics or arms after the fact. Code from an experiment that
lost is deleted from the product, leaving a short paragraph with the measured reason in the design doc.

## 9. Journal, log and records

- The lab repo is the notebook: every idea is prototyped and logged there, wins and failures alike.
- `LOG.md` stays one line per experiment. The detail is in the experiment README.
- Evidence (result rows, state samples, configs) goes in `records/` or the experiment directory and is committed
  the same day. Data over a few MB goes to shared storage with a committed pointer file (what, where, size,
  sha256).
- Every run writes to a new directory named for its author and start time. Never reuse, clear or delete a
  directory another run or agent made; copy into a record with a tool that refuses to overwrite. Failure: one
  agent reused another's run directory and deleted its first-day logs, and a later collect step overwrote the
  record's copies.
- Record quality and cost (speed, wall time, memory, energy) on every row. A row missing either is incomplete:
  fix the harness before the next run. Failure: a long run's rows had no speed at all because the server sent no
  timings and the client only summed what the server sent.

## 10. Reviews

- **Checker review**, before a checker's numbers are used (template part C): ground truth not readable by the
  system under test, no trivial or no-op pass, the effect verified and not a config string, no trust in
  writable evidence, guards for everything that must not change, an alternative valid solution passes, no flakes.
- **Outside review**, before anything that changes public claims: a model or person who is not the author reviews
  adversarially, without being told who wrote it. Ask your question in your own words and don't seed it with
  example criticisms; they steer the answer.
- **Check every review claim** against the code and data before acting on it. Reviewers invent specifics with
  confidence, and they are also right where you would bet against them. Send the verdicts back for rebuttal,
  check the rebuttals, and keep the result in `docs/reviews/`.
- **Fact-check before publishing**: an independent reader checks the page against primary sources (template part
  D): wrong or unsupported claims, every number, filler, privacy, and anything out of date after today's changes.

## 11. Private lab, public outlet

Keep two places with different rules: the private lab (code, harnesses, raw runs, preregistrations, journal) and
a public outlet (study pages, methods pages, data files, papers). Two tracks feed the outlet:

| | Benchmarks | Research |
|---|---|---|
| Goal | What works, on which hardware, for which job | Effects nobody has published |
| A claim is | A ranking or recommendation with an interval, cost and speed | A new effect with an interval, replicated |
| Novelty | Not required: practical, reproducible, current | Required |
| Not ready yet | Shown, labelled `exploration` | A stub: the question and the bar status, no numbers |

What goes where:

| private lab | public outlet |
|---|---|
| code, harnesses, tests | methods pages that describe them |
| raw run directories, transcripts | per-task result rows and summaries |
| preregistrations and amendments | the study page: question, method, results, limitations, what changed and why |
| research results, journal, ideas | stubs until the bar is cleared, then papers |

Rules for the outlet:
- Every published number comes from a data file in the outlet that a script rebuilds from the rows.
- Nothing is pushed to the outlet without the owner's go for that push. Build and preview it locally first.
- **Privacy guard.** Before every push, run `node scripts/privacy-scan.mjs --terms <private-terms-file> <outlet
  paths>`. The terms file (hostnames, people's names, private project names, employers) lives in the private lab,
  never in the outlet. The scanner also flags private IPs, home paths, emails and LAN hostnames on its own.
  Describe hardware by its product specs (model, chip, cores, memory, bandwidth), never by its hostname.
- Why a script and not a read: hostnames, home paths and private names hide in commands, meta tags and data
  files that nobody rereads before a push.

## 12. Re-order the queue after every result

The list of planned experiments is not a plan to be worked off from top to bottom. When a result comes in, look at the
whole queue again and run next what gets to the best final result soonest.

- Put first what can gain the most per hour of the scarce resource (the one GPU, the one device, the reviewer), and
  what other work waits for: a check that unblocks a merge, a short probe that can rule out a week of building.
- Cheap tests that can kill an idea come before the expensive build of it.
- Drop or push back a run whose answer no longer changes a decision. Confirmation runs, extra repeats and polish wait
  while something with a larger expected gain is ready.
- Two ideas that depend on each other run in the order that makes the second one's result usable: if B only pays
  together with A, A goes first.
- Whoever owns the queue may re-order it without asking. Say in one line what moved and why, in the journal.
- What does not move: a measurement that is already running is finished (or stopped for a stated reason, and logged),
  the interleaved order of arms inside one comparison stays as planned, and a preregistration is not changed because
  its experiment moved. Re-ordering picks which question is answered next, never which answer is kept.
- Why: queues fill in the order ideas come up. First come, first served lets a long run that only confirms something
  hold the device while a ten-minute test that would decide the next build waits behind it.
