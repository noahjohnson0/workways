# AGENTS.md snippet: research method

Paste the block below into the lab repo's `AGENTS.md`. It is the short form of `docs/methods/research-method.md`,
which has the reasons and the failures behind each rule.

```markdown
### Research method

- Before starting anything, search `LOG.md` and `experiments/` for the idea. If it was tried, read its verdict and
  write what you will do differently.
- Every experiment gets `experiments/<yyyy-mm-dd>-<slug>/README.md` from `docs/templates/experiment-README.md`
  (question, prior art, preregistration, method, result, verdict, shipped) and one line in `LOG.md`.
- Order: question, then `PRIOR_WORK.md` (with what the search did not cover), then `PREREG.md` (hypothesis,
  metric, unit of resampling, decision rule, stopping rules, negative outcomes), committed before the first run.
  Changes after the first held-out result are dated amendments; the text above them is not edited.
- Every arm runs under the same harness, prompts, limits and retries. A reference run states its mode and asserts
  it. Correctness gate before any speed claim. Checkers are reviewed adversarially by someone who did not write
  them (`docs/templates/review-checklist.md` part C).
- Every number shows its n and an interval and is labelled `exploration`, `development, n = k` or `final pass`.
  A research claim needs prior work written down, a 95% interval excluding zero on a preregistered measure, and a
  replication on a second seed set and a second model, scale or machine. A wide null is "not detectable at this
  sample size", never "no effect".
- Re-order the queue of experiments after every result, without asking: first what gains the most per hour of the
  scarce resource or unblocks other work, cheap tests that can kill an idea before its build, and nothing whose answer
  no longer changes a decision. Note what moved and why. Running measurements are finished, and the order of arms
  inside a comparison and the preregistration stay as they are.
- Negative results get a verdict (adopt, reject, park), the reason, and what would have to change to retry.
- Every row records quality and cost (speed, wall time, memory). Every run writes to a new directory named for
  its author and start time; never reuse or delete another run's directory. Evidence is committed the same day;
  large data goes to shared storage with a committed pointer.
- Nothing goes to the public outlet without the owner's go for that push, a local preview, and a clean
  `node scripts/privacy-scan.mjs --terms <private terms file> <paths>`. The terms file stays in the private repo.
```
