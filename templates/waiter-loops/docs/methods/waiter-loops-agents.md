## Waiting on jobs

- Every wait loop has a deadline (`deadline=$((SECONDS+N))`, about 2x the job's expected length).
- Wait on a pid file (`kill -0 "$(cat run.pid)"`), not `pgrep -f "<pattern>"`; if you must, bracket a character (`pgrep -f "[b]ench.py"`) so the loop cannot match itself.
- Stop waiting when the job is gone, even if its output file never appeared.
- Prefer the agent tool's background/monitor commands; they end with the session. A plain `ssh host 'until ...'` does not.
- Before ending a session, stop any loop you started. `scripts/waiter-sweep.sh --host <host>` lists orphans.
