# AGENTS.md snippet: claims and docs

Paste the block below into the repo's `AGENTS.md`. It is the short form of `docs/methods/claims-and-docs.md`, which
has the reasons and the failures behind each rule.

```markdown
### Claims and docs

- Every published number is a row in a committed data file, rebuilt into tables by a script in this repo, from
  inputs pinned by URL or revision and hash. If the script or the inputs can't be published, the number isn't.
- Every number names the machine completely: model and identifier, CPU and GPU core counts, memory size and rated
  bandwidth, OS version, changed system limits. Plus each system's version, the exact weights or data, every flag.
- Comparisons are like with like (plain vs plain, accelerated vs accelerated), show every competitor's fastest
  mode with a quality column, time every system on the same clock with the same warm-up, use 3+ interleaved
  repeats (median and spread; N=1 is labelled), and disclose resource trades next to the table. A tie is called a
  tie.
- Correctness claims name the reference, what was compared and what was not, and the tolerance. One word per
  meaning.
- README stays at 3-4 KB; other docs 15 KB or less, row data in JSONL. Present tense, no clock times, no notes about
  agents or sessions, no "X was not recorded". Lost experiments: delete the code, keep a paragraph in design.md.
  When a constant changes, search the docs for the old value.
- Sites, posts and release notes quote only numbers already in the README or docs, with the machine. No hype, no
  exclamation marks, no unprovable "first", "only" or "fastest". Unreleased: "coming soon", no numbers, no link.
  Posts are short, with no dates, clock times or incident logs; the detail is in the linked doc.
- A person reads every changed doc before a release; posts get an independent fact-check against the sources.
- `node scripts/docs-check.mjs` runs in CI. Never weaken a gate to make it pass.
```
