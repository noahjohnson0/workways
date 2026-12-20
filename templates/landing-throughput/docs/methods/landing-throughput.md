# Landing throughput: keep many agents landing instead of waiting

## Problem

One lead agent runs a dozen or more helpers that all change the same repository. Every helper reports progress, yet little lands. Adding helpers makes it worse, because the limit isn't writing code. It's one busy build machine, one queue, one red job or one unanswered question that everyone waits behind.

In one evening with about 20 helpers, half of all helper time went to waiting for tests, while CI itself took 3 minutes per change. Guessing would have blamed CI.

## The loop

Run it when landings slow down, and again after every few landings.

1. **Measure where time goes.** `scripts/agent-time.py --since 90 --active 20 <transcripts>` shows hours per kind of work and the last step of each active agent. Compare that with CI's median time and with the load on every machine.
2. **Name one bottleneck.** The thing most helpers wait on now, with a number: "six runs wait for a slot on one machine, two machines idle".
3. **Fix that one first.** A fix that frees everyone goes before any feature. Give it to the helper who knows the code.
4. **Reorder the rest.** See below. Tell each affected helper its new order in one message.
5. **Measure again.** The bottleneck moves. If nothing changed, the diagnosis was wrong.

## Order of work

1. Whatever breaks landing for everyone: a broken worker, a red main, a test that fails at random.
2. Whatever blocks a deploy that finished work waits for.
3. Changes others are stacked on. Agree on the order when several touch the same files, and have each one tell the next when it's on main.
4. Features.
5. Renames, refactors, benchmarks and docs that touch busy files. They wait, or run when machines are idle.

## What to look for

| Sign | Usual cause | Fix |
|---|---|---|
| One machine loaded, others idle | every helper uses the same default host | a runner that picks a free machine |
| Runs wait although slots are free | waiters all fell back to the first lock | whoever waits takes the first free slot, oldest first |
| Good changes reverted | a worker died before the first step and the change got the blame | retry on another worker, never revert when no step ran |
| Full suite run three times per change | rerun after each merge of main | one full run right before landing |
| A short exclusive benchmark stops all builds | it drains the queue on a shared machine | do it when the queue is empty, or compare CPU time |
| A helper is silent for long | a hung copy, or a prompt waiting for a person | look at its last step, restart only its own process |

## Rules for helpers

- Run the tests a change can affect while working, and the full suite once, right before landing.
- Don't repeat the full suite after a clean merge of main that didn't touch your files.
- A failure that looks unrelated: run that one test on plain main, and say what you found. Don't rerun everything and hope.
- Land small parts as soon as each is complete and safe alone.
- Start independent runs at the same time on different machines. Nothing else runs beside a measurement.
- Wait with one command that ends when the result is there (see the `waiter-loops` cluster).

Faster must not mean less checked. Don't drop a test, raise a limit or skip a platform to get through. If CI doesn't cover something, the helper runs it before landing.

## What the lead does

- **Keeps one shared brief** that every helper reads: machines, landing rules, known failures with the name of whoever fixes them. Helpers read it once at the start, so send a message when it changes.
- **Answers people first.** Slow commands go to the background, so the chat stays free.
- **Batches questions for the person**, each with a recommendation, and keeps working on everything that doesn't depend on the answer.
- **Asks before** deploys to a live service, outages, deleted data and spending. Being in a hurry changes the order of work, not who decides.
- **Verifies before repeating a claim.** Helpers report causes with confidence. Check the ones that change the plan.
- **Checks shared machines' owners.** Borrow idle machines with a yes, tell the other users, work in a folder of your own, and clean up.

## Gotchas

- **The safety net can be the bottleneck.** Automatic reverts caused by a broken worker cost more than the faults they caught. Read the failed job before landing the same change again.
- **Know every way a change goes live.** "Nobody deploys" held back the helpers, but the app's own update channel shipped the same commit within the hour, and the fault it was meant to hold back happened. Before relying on a hold, list every path: release jobs, auto-updaters, deploy-on-merge, a teammate's install script. Hold the change itself, with a flag or by not landing it.
- **A red test everyone knows about still costs everyone.** Each helper reruns and explains it again. Give it one owner the second time it's reported.
- **The machine you pass data through can drop out.** Send large copies in parts, check each part, and retry only the part that failed.
- **Landed isn't live.** Keep a list of what is landed but not deployed, and what blocks each deploy.
- **Pausing other work is a favor with an end.** Write down who paused what, and give the machine back.
- **More helpers add load.** Before starting one, ask which machine it'll test on.
- **A land can answer with an error and still go through.** After a gateway error, look for your title in the log before you try again. Then compare the landed files with the ones you tested, since another change can slip in between.
- **Merged cleanly is not the same as right.** Read what main changed in the code next to yours. New locks, limits and records there may apply to your change too.
- **Renames go last, as a script.** Keep a rename as a replay script that reports every phrase it no longer finds. Land the quiet files first and replay on a fresh checkout when the busy ones are in.
- **Build numbers made from the build time lie about order.** Running an old release job again ships old code as the newest version. Order releases by when the change landed.
- **Don't touch a checkout while its build is queued.** If the sources haven't been copied yet, the run tests half-finished code.
- **Shared scratch folders mix things up.** One helper's commit got another's message. Give each helper a folder of its own from the start.
- **A switch may not do what its name says in the installed version.** We let CI and GPU jobs run side by side in the settings, and jobs still waited, because only newer code honored the setting. Watch one real job after you flip it.
- **A machine given to everyone as the spare becomes the next bottleneck.** When you take two machines out of the pool, look at the load on the third.
