## Landing while other agents land

- While working, run only the tests your change can affect. Run the full suite once, right before landing.
- After a clean merge of main that didn't touch your files, don't run the full suite again.
- An unrelated failure: run that one test on plain main and report it. Never weaken or skip a test to get through.
- If your run waits more than a few minutes, look for a free machine before you keep waiting.
- Land small, complete parts. Tell the agent stacked on you when yours is on main.
- If your land is reverted, read the failed job first. When the worker died before the first step, the change isn't the cause.

Method: docs/methods/landing-throughput.md
