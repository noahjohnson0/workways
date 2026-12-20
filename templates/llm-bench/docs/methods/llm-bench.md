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
that isn't yours and used 20% CPU or more. It also reads temperatures, fan speed, thermal pressure and system watts
without sudo (SMC and HID sensors), plus an optional room-temperature and wall-power source over HTTP
(`MACHINE_STATE_AMBIENT_URL`), and sums energy so you can report tokens per joule. The sampler drops itself to
background priority (efficiency cores, throttled I/O), so it doesn't take CPU from what it watches. Check the host
before starting too: who holds it, who holds the GPU lock.

What it catches: your own side jobs (a 313 GB file move at ~300 MB/s ran during two benchmark sessions and nothing in
the results said so), other agents' jobs started on a host you reserved, swap growth, thermal throttling. If your
fleet already scrapes node_exporter into Prometheus or VictoriaMetrics, past windows can be recovered from there,
but only for what it scrapes; GPU % usually needs a textfile collector fed from ioreg.

### Energy, and why phones need care

Put joules per token and mean watts in every result row, next to tok/s, and name the source. Write "not measured" when there is no valid
reading. Two units or two engines that run at the same speed can differ a lot in energy, and on a phone that decides how soon it throttles.

- **Battery current with the cable in is useless for this.** It shows what flows into or out of the battery, so the charger hides the load
  ([Perfetto's notes](https://perfetto.dev/docs/data-sources/battery-counters)). Unplug and run adb over Wi-Fi, or use a hub that can cut the power.
- **Some phones have energy counters per part** (CPU, GPU, NPU). `adb shell dumpsys powerstats` lists the channels, perfetto's `android.power`
  source reads them with `collect_power_rails`. Not every device has them.
- **Check a counter before you trust it:** it must rise under load, the right channel must react to the right unit, and you need to know how often
  it updates. A listed channel can be dead.
- **Say what is missing.** Memory is often not its own channel, and it is a large share of LLM decode.
- **Subtract idle**, measured in the same session with the screen in the same state, and give both numbers.
- **Validate before the first long run, not after the last.** A log full of readings that mean nothing looks exactly like a good one.

## 4. Name the machine completely

"M4 Pro" is not a machine. The same chip name ships with different CPU and GPU core counts, memory sizes and
memory bandwidth, and every one of them moves tok/s. Every result, table and README sentence that quotes a
number names: model and identifier (`MacBook Pro, Mac16,7`), chip with CPU and GPU core counts (`M4 Pro, 14-core
CPU, 20-core GPU`), memory size and rated bandwidth (`48 GB, 273 GB/s`), OS version, and the GPU memory limit if
you changed it (`iogpu.wired_limit_mb`). Read them from the machine, never from memory:

    system_profiler SPHardwareDataType SPDisplaysDataType | grep -E 'Model Identifier|Chip|Total Number of Cores|Memory:'
    sw_vers -productVersion; sysctl iogpu.wired_limit_mb

`machine_state.py sample` writes these into the first line of every state file.

## 5. Preflight the server; set every default you care about

Runtimes disagree on defaults that decide whether a run means anything. mlx-vlm ships prefix caching off
(`APC_ENABLED=0`) and thinking off (no `--enable-thinking`); llama.cpp has both on. A 1M-context agent run on
mlx-vlm re-prefilled 230K tokens on every request: 157 requests, 0 cached tokens, 2.6 h of a 3.9 h run, compared
against a llama.cpp run that cached. Nobody looked at the server log until hour four.

Run `scripts/llm_preflight.py` after the server is ready and before the run, and stop on failure:

    python3 scripts/llm_preflight.py --port 8104 --model NAME --thinking --ctx 1048576 --out out/preflight.json || exit 1

It sends two real chats, the second extending the first, and checks: speed is reported, the model reasons, the
second request hits the prefix cache (`timings.cache_n` or `usage.prompt_tokens_details.cached_tokens`), and the
server's context (llama-server `/props`) is what you asked for. Then write each setting you depend on (cache,
thinking, context, KV type, batch sizes) explicitly into the launch command with a comment, and diff two runtimes'
settings before you diff their numbers.

## 6. Check the first rows of a new runtime before the long run continues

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

## 7. Docker under colima sees only $HOME

colima mounts the home directory into its VM by default. A harness that runs its jobs in Docker and lives on an
external volume (`/Volumes/...`) starts containers that see an empty mount (`can't open file '/app/worker.py'`).
Keep the harness copy under `~` (weights can stay on the external volume; only the files Docker mounts matter), or
add the volume to colima's mounts.

## 8. Replacing a script while it runs

bash reads a script as it executes. Copying a new version over a running driver (`scp`, `cp`) rewrites the same
inode and the running instance can execute garbage. Write the new file next to it and `mv` it into place: the
running bash keeps the old inode.


## 9. Swap: check it before the run, record it per row

An idle process holding memory you don't see can still cost you. On a 48 GB Mac an idle voice server sat on 23 GB of
compressed and swapped memory for days; the first prefill after mlx-vlm loaded 32 GB of weights ran at 294-369 tok/s
instead of ~640, because the kernel was compressing and decompressing that process's pages. Other engines on the same
machine showed no swap-ins at all, so the damage was invisible unless you looked per engine.

- Before a run: `sysctl vm.swapusage`. Don't start with more than ~2 GB swapped; find the holder (`footprint`, top
  by compressed memory) and clear it, or write down why not.
- Per row: swap used at start and end, and the swap-in / decompression deltas from `vm_stat` during the row. With
  those you can show which rows were touched instead of guessing.

## 10. Comparing against other engines: run them their way

A comparison is only as good as the worst-configured competitor in it. Before publishing:

- Use each project's own recommended settings for its default and its fastest mode, from its README, launch script
  or docs, and cite the file and commit. Every flag you turn off (an accelerator path, a cache, a drafter, a KV
  format) needs a written reason, or a rerun with it on.
- Run the paths they advertise. If their headline number comes from a CLI bench and you measured their HTTP server,
  measure the CLI too, on your prompts.
- Same weights where possible; otherwise record each file's quant type, bits per weight and size, and add a closer
  match (a GGUF at the same bits per weight as the MLX file) rather than comparing a 35 GB file to a 32 GB one silently.
- Same prompts, same context size, same generation length, same chat template and thinking setting for everyone.
  Short canned prompts favor speculative decoding (code drafts well); long real text is harder. Say which you used.
- Same retry and contention rules for every engine, applied the same way; record retries per row.
- Have someone hostile review the method before you publish: "what would their maintainer object to?"

## 11. "Lossless" speculative decoding: check it against the engine's own greedy

A speculative mode is lossless when its output equals the same engine's plain greedy output, token for token. Many
aren't: verifying k tokens in one batched pass rounds differently from k one-token passes, so the greedy argmax
flips somewhere and the text diverges (in practice within 3 to 80 tokens). Check every engine's claim the same way:
plain greedy stream and speculative stream, same prompt, 256 tokens, report the first differing position. Quality
differences between engines are a separate question: teacher-force each engine's own tokens through a reference
model and compare agreement and KL.

## 12. One GPU, many agents: hold the lock only for GPU work

With several agents sharing a benchmark Mac through a lock file (`lockf -k ~/.cache/gpu.lock cmd`), the lock must
wrap only the GPU run. One agent wrapped `tar -xf -` (waiting on a stdin pipe) and another wrapped a full build in
the lock; the benchmark queued behind them for minutes. Copy, extract and build first without the lock (at
background priority), then `lockf -k ~/.cache/gpu.lock ./run.sh`. A benchmark driver should take the lock per row,
not for the whole run, so short tests can slot in between rows without ever landing inside one.

## 13. Pin the prompts and refuse anything else

Publish numbers only from a prompt set anyone can rebuild: public sources (book text, source code at a tagged
release), a pinned tokenizer revision, exact lengths, a manifest with sha256 of every prompt file. Make the bench
script refuse unpinned prompt files unless an override is set, and write the prompt set name and hash into every
row. Old numbers measured on anything else get removed, not footnoted.

## 14. Check the basics before tuning for a few percent

It is easy to spend days on steps of 1 to 3% while something underneath costs ten times as much. Before a round of
small optimizations, and again after an OS update or a new model file, measure what everything rests on:

- **Storage.** If the engine reads weights from flash or SSD during a run, time that read on its own, then time a
  fresh copy of the same file in the same session, in turns. The same bytes can read noticeably slower from an old
  file than from a new one. Check the sha256, then run
  the engine on both files: a faster read test is not yet a faster answer, because the engine may read in another
  pattern or hardly wait for storage at all. If you swap files, compare speeds only on one side of the swap.
- **The other engine's storage too.** If the competitor's file reads slowly, measure its engine on a fresh
  copy before you quote the comparison.
- **Heat inside the work.** A limit that is checked between two calls never sees a peak in the middle of one. Sample
  every few milliseconds, over several long prompts in a row, and report the highest reading. A safety limit counts
  as working only after a run that tried to break it.
- **Quality, started early.** A change that can alter answers needs a quality test, and that is usually the longest
  job you have. Start it the day the change first runs, beside the speed work. Until the verdict is in, its speed is
  a test and not a result.
- **Your own last record.** Before you repeat a claim, open the newest record. Older numbers stay in memory longest.

## 15. Every compute unit, and no idle hardware

When you write or tune an engine, list every unit the device has on day one: CPU, GPU, NPU, matrix units, copy
engines. Each gets a plan or a measured reason against it. Otherwise the work stays on the unit the first version
happened to use.

The device is the scarce part. Write competing paths at the same time, and have the next test ready before the
current one ends. Work waits for hardware, never for an agent. Code for a path that loses costs little next to hours
in which the device had nothing to run.

When a machine is taken away or has to be shared, go through every waiting job again and ask which other machine could
do it, even at half the speed. The choice of machine was made when both were free, and nobody revisits it unprompted.
A slow run on a device that would stand idle overnight beats a fast one that waits. Pairs stay on one machine: compare
two arms only where both ran, and write down before the first look how results from two machines are pooled.
