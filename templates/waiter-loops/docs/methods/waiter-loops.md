# Waiter loops: wait on a job without leaving a loop behind

## Problem

An agent that starts a long job usually waits for it with a shell loop:

```bash
ssh gpu-box 'until grep -q "passed" run.log; do sleep 20; done; tail run.log'
```

The agent's session ends, crashes or is closed. Nothing tells the loop. It keeps polling forever on the remote host, holding an ssh session and showing up as "something is still running" in every later check. On one fleet of compute machines, a single afternoon turned up: two 2-day-old loops waiting on a benchmark that had long finished, a 3-day-old loop waiting on a log in a worktree that had since been deleted, and a 5-hour-old loop waiting on a test log nothing had written to since morning.

Some of those loops could never have ended, even with the agent alive:

- **The check matches the waiter itself.** `until ! pgrep -f "bench.py run_1"; do ...` waits for the job to exit. `pgrep -f` matches full command lines, and the loop's own command line contains `bench.py run_1`. On Linux, pgrep skips only itself, so the loop's own shell always matches. On macOS, pgrep skips its ancestors, so one loop alone works, but start a second loop with the same pattern (a retry, a second agent, a status probe) and each one keeps the other alive.
- **The file it waits on never appears.** The job died before writing it, wrote to another path, or its worktree was removed.
- **No deadline.** A loop with no upper bound turns every failure above into "forever".

## Rules

1. **Give every wait a deadline.** macOS has no `timeout` by default; use a deadline in the loop:
   ```bash
   deadline=$((SECONDS + 3600))
   until grep -q passed run.log || [ $SECONDS -gt $deadline ]; do sleep 20; done
   ```
   Pick the deadline from the job's expected length, about 2x, not "a day to be safe".
2. **Wait on a pid, not a pattern.** Have the job write its pid, then wait on that:
   ```bash
   nohup ./bench.sh > run.log 2>&1 & echo $! > run.pid
   until ! kill -0 "$(cat run.pid)" 2>/dev/null || [ $SECONDS -gt $deadline ]; do sleep 20; done
   ```
   If you must use `pgrep -f`, bracket one character so the pattern cannot match its own text: `pgrep -f "[b]ench.py run_1"`. The regex `[b]ench` matches `bench`, but the literal string `[b]ench` in the waiter's command line does not.
3. **Check that the file can appear.** Fail fast if the job is gone and the file is missing, instead of waiting for a file nobody will write:
   ```bash
   until [ -s done.json ] || ! kill -0 "$(cat run.pid)" 2>/dev/null || [ $SECONDS -gt $deadline ]; do sleep 20; done
   ```
4. **Prefer the harness's own waiting.** If the agent tool has background commands or a monitor that reports when a command exits, use that: the harness stops it with the session. A loop started with plain `ssh host '...'` does not die with the agent; one started with `ssh -tt` gets a hangup when the connection drops, which helps for crashes but not for an agent that leaves the connection open.
5. **`while true` is for supervisors only** (a tunnel or server kept alive on purpose). Name it in the machine's notes so a sweep can tell it from a stuck waiter.

## Sweep

`scripts/waiter-sweep.sh` lists shell loops (`sh/bash/zsh -c` with `until`/`while` and `sleep`) older than `--min` minutes, locally or on ssh hosts, and flags:

| flag | meaning |
|---|---|
| `SELF` | a `pgrep -f` pattern in the loop matches a waiter's own command line, so it may never end |
| `STALE` | every file the loop names is missing, or untouched for `--stale` minutes |
| `no-deadline` | no `timeout`, deadline, `$SECONDS` or attempt counter in the loop |

```bash
scripts/waiter-sweep.sh --host gpu-1 --host gpu-2 --host local          # list
scripts/waiter-sweep.sh --host gpu-1 --kill                             # SIGTERM SELF or STALE loops
```

It is a dry run unless `--kill` is given, and `--kill` only touches loops flagged `SELF` or `STALE`. Loops that are just old with `no-deadline` are listed for a human to judge. Before killing loops on a shared machine, check who started them: a loop that looks stale to you may belong to someone else's session that is still waiting on purpose.

## Gotchas

- Finding loops by command line also finds the sweep's own `ssh` and `ps`; the script skips itself, but an ad hoc `pgrep -f until` will list your own probe.
- An agent's shell tool often wraps every command in `zsh -c 'source <snapshot>; ...'`. If that command holds a loop, the sweep sees the wrapper; the loop text is further along the command line, and long command lines get cut at 200 characters in the report.
- Killing the loop does not kill a child it is blocked in (`ssh`, `sleep`): the sleep ends on its own; an `ssh` child of a killed loop may need its own kill.
