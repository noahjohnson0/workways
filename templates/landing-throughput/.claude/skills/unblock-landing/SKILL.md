---
name: unblock-landing
description: Find what keeps parallel agents from landing their changes, fix that first and reorder the rest. Use when the user asks what the bottleneck is, why landing is slow, for an ETA on many open changes, or to "auto optimize" or "get everything landed".
---

# Unblock landing

Read `docs/methods/landing-throughput.md` for the reasons. Run this loop until the open work is on main.

1. **Measure**, in parallel and in the background:
   - `python3 scripts/agent-time.py --since 90 --active 20 <transcript folder>`
   - the last 20 CI runs: how long, how many failed, which job failed first
   - load, running jobs and waiting jobs on every build machine, idle ones included
2. **Name one bottleneck** with a number, and tell the user in one line.
3. **Fix it first.** Send it to the helper who knows that code, as its own small change.
4. **Reorder.** Broken landing first, then what blocks a deploy, then what others are stacked on, then features. Renames, refactors and benchmarks last. One message per affected helper: the new order and why.
5. **Update the shared brief**, and message the helpers who have already read it.
6. **Measure again** after a few landings.

Limits that hurry doesn't change: no dropped tests, no raised limits without the user's yes, no stopping jobs you didn't start, and a question to the user before a live deploy, an outage or deleted data. Collect those questions, give each a recommendation, and keep working on the rest.
