# Benchmarking local LLMs: settings and recording that don't lie

Lessons from benchmarking Qwen4-35B-A3B on llama.cpp and mlx-vlm against older runs (2026-12-16). Each one cost a
rerun or a comparison that could not be made.

## 1. Context length comes from the model under test

Set `-c` / `--ctx` from the model's native context (GGUF `<arch>.context_length`, config.json
`max_position_embeddings`), capped only by what the machine holds with those weights. Check the fit by starting the
server and reading its KV/compute buffers and `memory_pressure`.

Never copy the context size from an older run, a script default or a harness doc. Those numbers were often forced by
the old run's model. Example: an agent benchmark ran at 131K because the previous model was 118 GB and nothing bigger
fit. A 1M-context, 60 GB model run at that setting hit `context_overflow` at turn 23 of 30 (its reasoning is kept in
context, so the session passed 200K). At 1M it scored 68/68 on the same session. If you cap below native, say so up
front with the reason.

## 2. Measure speed on the client, always

Record decode tok/s, prefill tok/s, wall time, tokens generated, peak context and peak memory in every result row,
for every server. Don't rely on the server to report timings: llama-server returns a `timings` object, other servers
(ds4-server here) return none, and a harness that only sums server timings silently writes rows with no speed. That
made a model-vs-model speed comparison impossible weeks later.

- Time every request in the client (total request ms, request count) whatever the server sends.
- Count requests that came back without server timings and print a loud flag on the row when there are any.
- A run whose rows lack speed is incomplete: fix the harness before the next run.

## 3. Always know what else the machine was doing

A tok/s number means little without the machine's state while it was measured. Sample the machine for the whole run
and keep it next to the results (`scripts/machine_state.py`, stdlib Python, no sudo):

    python3 scripts/machine_state.py sample out/state.jsonl --interval 5 --until-pid $$ --label my-run &
    ...run the benchmark...
    python3 scripts/machine_state.py summary out/state.jsonl --ignore 'llama-server|my_harness' > out/state_summary.json

Each sample: load average, memory pressure free %, swap, wired and compressed GB, GPU device/renderer % and GPU memory
(ioreg), thermal and performance warnings (pmset), disk MB/s (iostat), top processes. The summary flags every process
that isn't yours and used 20% CPU or more. Check the host before starting too: who holds it, who holds the GPU lock.

What it catches: your own side jobs (a 313 GB file move at ~300 MB/s ran during two benchmark sessions and nothing in
the results said so), other agents' jobs started on a host you reserved, swap growth, thermal throttling. If your
fleet already scrapes node_exporter into Prometheus or VictoriaMetrics, past windows can be recovered from there,
but only for what it scrapes; GPU % usually needs a textfile collector fed from ioreg.

## 4. Check the first rows of a new runtime before the long run continues

A new server or runtime can serve something different from what you think. Look at the first result row and the
first few transcript entries before letting a multi-hour run go on:

- Timings present (or the client-side ones, with the missing flag).
- Reasoning present on thinking models, in the same share of replies as on the other runtime.
- Tool calls parsed (not left as text in `content`).

Gotchas seen with mlx-vlm's OpenAI server (`python -m mlx_vlm.server`, main, Dec 2026):

- It answers `GET /v1/models` and `/health` while the model is still preloading and returns 503 to chat requests.
  Readiness = a real one-token chat completion that succeeds (`scripts/llm-ready.sh`).
- `model` is a required request field, and the server loads whatever path it names. Send the exact path the server
  preloaded, or it loads a second copy.
- Thinking is off unless the server starts with `--enable-thinking`: it sends `enable_thinking=false` to the chat
  template. llama-server sends nothing, so the template default (thinking on) applies. Same weights, different
  behaviour, and the first run looked fine except that 0 of 22 replies had reasoning.

## 5. Docker under colima sees only $HOME

colima mounts the home directory into its VM by default. A harness that runs its jobs in Docker and lives on an
external volume (`/Volumes/...`) starts containers that see an empty mount (`can't open file '/app/worker.py'`).
Keep the harness copy under `~` (weights can stay on the external volume; only the files Docker mounts matter), or
add the volume to colima's mounts.

## 6. Replacing a script while it runs

bash reads a script as it executes. Copying a new version over a running driver (`scp`, `cp`) rewrites the same
inode and the running instance can execute garbage. Write the new file next to it and `mv` it into place: the
running bash keeps the old inode.
