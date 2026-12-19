# Review checklist

Answer each item yes or no, with evidence (file:line, command and output). Write findings to
`docs/reviews/<target>-<date>.md` with a severity and a suggested fix for each.

## A. Experiment, before it starts

1. Is there a LOG.md search result for this idea, and does the README say what is different this time?
2. Is PRIOR_WORK.md written, with what the search did not cover?
3. Is the PREREG committed (give the commit) before the first held-out run?
4. Is the held-out set fixed by a file and hash, and was no parameter tuned on it?
5. Does every arm run under the same harness, prompts, limits, sampling and retry rules?
6. Does the reference run state its mode explicitly and assert it in its output?
7. Is the correctness gate defined, and was the reference's own noise measured?
8. Are the stopping rules and the negative-result list written?

## B. Result, before it leaves the lab

1. Does every number show its n and an interval, or "too close to call"?
2. Is every number labelled exploration, development (n = k) or final pass?
3. Is the machine named completely next to every number?
4. Does each number trace to a committed result row, and does a script rebuild it?
5. Was the effect replicated (second seed set and a second model, scale or machine), reported separately?
6. Are negative results and flagged regressions shown with the same prominence as gains?
7. Is the verdict adopt, reject or park, with what would have to change for a retry?

## C. Checker or grader, before its numbers count

The reviewer is not the author and assumes the system under test is adversarial.
1. Is the expected answer unreadable by the system under test (not in its files, environment, prompt or logs)?
2. Do different seeds change every value that matters?
3. Does doing nothing, or answering with every candidate, score below a pass?
4. Does the check verify the effect (the request succeeds, the file has the right content) and not only a
   config string?
5. Does it treat anything the system under test can write as evidence? Can its tools be shadowed?
6. Is there a guard for everything that must not change, recorded at setup?
7. Does an alternative valid solution pass?
8. Is the check side-effect free, time-bounded, and stable over 5 runs of the reference solution?
Write each shortcut you tried as a committed test.

## D. Page or post, before it is published

1. Wrong or unsupported claims: check each sentence against the primary source (code, rows, record) and give
   file:line for each finding.
2. Numbers: every number matches its source exactly. List the ones checked.
3. Filler and hype: headings that promise what the text does not show, vague effects with no measured number.
4. Privacy: no hostnames, IPs, home paths, emails, people's names, or private project names, in the text, the raw
   HTML and the meta tags. Run `scripts/privacy-scan.mjs`.
5. Out of date: anything today's changes made wrong, and anything the page credits to a published tool that only
   exists in an unpublished one.

## E. Outside review, before a release that changes public claims

1. The reviewer is not the author and is not told who wrote it.
2. The question is relayed in your own words, with no example criticisms.
3. Each claim is checked against code and data: CONFIRMED, PARTLY, WRONG, or already FIXED by an open change.
4. The verdicts went back to the reviewer for rebuttal, and the rebuttals were checked too.
5. The result is kept in `docs/reviews/`.
