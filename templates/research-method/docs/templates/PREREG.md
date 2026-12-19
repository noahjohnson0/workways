# Preregistration: <experiment>

Version 1, <date>. Written before any result on the held-out set existed. Changes after the first held-out
evaluation are dated amendments at the bottom; the text above them is not edited.

## 1. Question and primary claim

<The one quantity that is the headline, whatever its sign or size.>

## 2. Arms

| Arm | Description |
|---|---|
| 1. Baseline | <exact version, weights or config hash> |
| 2. <treatment> | <...> |
| 3. Reference | <what someone would use instead, untouched> |

All arms share: <harness, prompts, limits, sampling, retries>. Compute matching: <budget per arm, and which
matching is primary if two disagree>.

## 3. Data and split

- Train or tuning set: <...>. Parameters are tuned only here.
- Held-out set: <...>, fixed by <file and hash> before any tuning.
- Seeds: <list>, at least <k> per reported number.

## 4. Metrics and analysis

- Primary metric: <definition>.
- Unit of resampling: <task | task family | seed>. Intervals: <method, level, resamples>.
- Paired comparisons: <how pairs are formed>.
- Every reported number shows its n.
- Confirmatory comparisons: <C1, C2, ...>, corrected with <method> at family-wise <alpha>. Everything else is
  exploratory and labelled.
- Checkpoint or configuration reported: <chosen how, without looking at held-out results>.

## 5. Power

<Assumptions (variance components, base rate). Smallest effect detectable with ~80% power at the planned n.
A difference below it whose interval includes zero is reported as "not detectable at this sample size".>

## 6. Hypotheses and decision rules

- H1: <...>. Supported if <interval rule and minimum effect>.
- H2: <...>.
- Prior expectation, written so it can be wrong: <...>.

## 7. Controls and correctness gates

- Reference runs state their mode explicitly and assert it in their output.
- Correctness gate: <bit-identical | agreement >= x | KL <= y> against <reference>, checked <when>.
- Regression suite: <items>, flagged if <threshold>.
- Checker review: every checker passes `docs/templates/review-checklist.md` part C before its numbers count.

## 8. Stopping rules

- Stop at the first of: <budget>, <wall clock>, <memory ceiling>, <divergence>, <no validation gain for k checks>.
- Config committed before launch. No tuning on held-out data. At most <n> configurations explored, all reported.
- No extending a run after seeing held-out results; a longer run is a new experiment.
- A held-out evaluation is rerun only after an infrastructure failure, and both results are logged.

## 9. What counts as a negative result

<List every outcome that is a negative result, reported with the same prominence: no detectable effect, gain on
seen data only, simpler arm matches, regression, could not finish within limits.>

## 10. Threats to validity

<Sample size, same team wrote tasks and checkers, quantization, simulated environment, sampling noise.>

## 11. Release

<What is published with the write-up: code, configs, per-item results, seeds. A table that cannot be recomputed
from the released per-item file is not reported.>

## Amendments

(none yet)
