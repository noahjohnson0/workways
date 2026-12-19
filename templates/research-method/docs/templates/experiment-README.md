# <title>: <one line on what was tried>

Status: <planned | running | done | parked>. Owed: <what is still missing, or "nothing">.

<!-- Copy to experiments/<yyyy-mm-dd>-<slug>/README.md. Keep every section; write "none" rather than deleting one.
Add one line to LOG.md when the verdict is in. -->

## Question

<What we wanted to know or improve, on what, measured how. The starting gap, with its source.>

## Prior art

<What others published or shipped, checked before any code. Link PRIOR_WORK.md if it is longer than a few lines.
Say what the search did not cover.>

## Preregistration

<Link PREREG.md, or for a small experiment: expectation, decision rule, stop rules, held-out set. Committed before
the first run (give the commit).>

## Method

<What was built and run. The machine, named completely (model and identifier, chip with CPU and GPU core counts,
memory and rated bandwidth, OS version, any changed system limit). Software versions, weights or datasets with
hashes, every setting that differs from a default and why. The correctness gate.>

## Result

<The numbers with n and intervals, each labelled exploration, development (n = k) or final pass. Links to the
evidence: result rows, machine state, configs (records/ path or shared-storage pointer). What could not be measured
and why.>

## Verdict

<adopt | reject | park, and why. For a reject or park: what would have to change to try again.>

## Shipped

<The PR that shipped it, "private" (kept out of public repos, their docs and posts), or "nothing".>
