# Shared box OOM: one heavy job at a time, each one capped

## Problem

A shared Windows/WSL GPU box was used by several coding agents at once, about six. It kept dying: every `wsl` call
returned `Wsl/Service/E_UNEXPECTED` ("Catastrophic failure"), the whole Linux VM restarted, and every running job and
tmux session on it was lost. It happened three times in one day.

## Cause

System RAM, not GPU VRAM. Each agent launched its own heavy jobs (Blender renders, segmentation, 3D reconstruction,
fitting) in parallel with the others. One 20 GB Python job plus the rest filled the 22 GB WSL memory limit. Inside
WSL2 a guest OOM does not reliably kill one process and carry on: the VM wedges or restarts, and it takes everything
with it.

There was an advisory GPU lock. It did not help:

- Agents did not all use it. An advisory lock that one agent skips is no lock.
- It was a GPU lock. CPU-only heavy jobs (meshing, point-cloud work, big NumPy) never touched it, and they used as much
  RAM as the GPU jobs.
- It said nothing about memory. Two jobs that each fit alone do not fit together, and one job that does not fit alone
  needs a cap, not a lock.

## Fix

1. **One machine-wide lock for every heavy job, GPU or not.** `scripts/heavy` takes an `flock` on a shared lock file
   and runs the job while holding it. A second caller queues (or, with `--no-wait`, exits 75). Every agent on the box
   calls it; the AGENTS.md block in `shared-box-oom-agents.md` says so. "Heavy" means anything that can use more than
   a few GB of RAM or any GPU: renders, training, inference servers, reconstruction, segmentation, big builds.
   ```bash
   scripts/heavy --name colmap -- colmap mapper --database_path db.db --image_path imgs --output_path sparse
   scripts/heavy status          # who holds the lock, free RAM, whether the cap and an OOM guard work
   ```
2. **A per-job memory cap.** `heavy` runs the job in a systemd scope with `MemoryMax` and no swap:
   ```bash
   systemd-run --user --scope -p MemoryMax=12G -p MemorySwapMax=0 <cmd>
   ```
   A job over its cap is killed by the kernel inside its own cgroup (exit 137) and the VM stays up. This needs systemd
   in WSL (`[boot] systemd=true` in `/etc/wsl.conf`, then `wsl --shutdown`) and cgroup v2. `heavy` checks that the
   cap is actually enforced by reading `memory.max` from inside a test scope, and falls back to `prlimit --as` if not.
   `--as` limits address space, not resident memory: CUDA and some JIT runtimes reserve huge virtual ranges and fail
   at init under it, so set `HEAVY_AS_FALLBACK=0` for GPU jobs on a box without the systemd cap.
3. **earlyoom inside WSL.** The last line of defence, for whatever runs outside `heavy`. It kills the largest process
   when available memory gets low, before the kernel OOM path wedges the VM.
   ```bash
   sudo apt install earlyoom
   # /etc/default/earlyoom
   EARLYOOM_ARGS="-m 6 -s 100 -r 300 --prefer '(^|/)(python3?|blender|colmap)$' --avoid '(^|/)(systemd|sshd|tmux: server)$'"
   sudo systemctl enable --now earlyoom
   ```
   `-s 100` makes it act on RAM alone; waiting for swap to run out as well is too late on WSL. `systemd-oomd` works
   too, but it acts on cgroup pressure and needs more setup.
4. **Size WSL itself.** `%UserProfile%\.wslconfig` on the host (`scripts/wslconfig.example`): `memory=` about 70% of
   host RAM, `swap=` 8-16 GB, `autoMemoryReclaim=gradual` so freed page cache goes back to Windows. Then
   `wsl --shutdown`. The distro's root filesystem is an `ext4.vhdx` on the host's C: drive, so a full C: breaks WSL
   the same way. Watch host free space from Windows; `df` inside WSL shows the vhdx's virtual size, not the host's.
   Move the distro to a bigger drive with `wsl --export` and `wsl --import` if C: is tight.
5. **A free-memory check before start.** `heavy` waits (after taking the lock) until `MemAvailable` is at least
   `HEAVY_MIN_FREE_GB`, because light jobs, page cache held by other agents, and editors all sit outside the lock.
6. **Detached jobs with checkpointed stages.** Start long jobs so they survive the agent's shell, and split them into
   stages that leave a marker when done, so a VM restart costs one stage, not the whole pipeline:
   ```bash
   # run.sh
   set -euo pipefail
   stage() {   # stage <name> <cmd...>: skip if already done
     local n=$1; shift
     [ -e "out/.done-$n" ] && { echo "skip $n"; return 0; }
     "$@" && touch "out/.done-$n"
   }
   stage segment scripts/heavy --name segment -- python segment.py
   stage recon   scripts/heavy --name recon   -- python recon.py
   stage fit     scripts/heavy --name fit     -- python fit.py
   ```
   ```bash
   setsid nohup bash run.sh > out/run.log 2>&1 < /dev/null &
   ```
   Each stage must write its outputs atomically (to a temp name, then `mv`) so a stage killed halfway does not leave
   files the next run takes as finished.
   `setsid` survives the agent exiting, not a VM restart. Only the markers and outputs on disk survive that.
7. **Recovery when it is already wedged.** On the Windows host, elevated: `scripts/wsl-recover.ps1`. It runs
   `wsl --shutdown`, kills leftover `wsl`/`wslhost`/`wslrelay`/`wslservice` processes, runs
   `Restart-Service WslService` (`LxssManager` on the old inbox build), checks C: free space, then runs a real command
   in the distro and fails if it does not answer. Then restart jobs from their checkpoints.
8. **Tell the agents.** Paste `docs/methods/shared-box-oom-agents.md` into the box's `AGENTS.md` (and each repo that
   runs jobs there). The rule is short on purpose: all heavy jobs through `heavy`, never in parallel.

## `heavy` settings

| env | default | meaning |
|---|---|---|
| `HEAVY_LOCK` | `/tmp/heavy.lock` | lock file; every agent must use the same path |
| `HEAVY_MEM` | `12G` | per-job cap (`--mem` overrides); `0` = no cap |
| `HEAVY_MIN_FREE_GB` | `8` | wait for this much available RAM before starting; `0` = skip |
| `HEAVY_LOCK_WAIT` | `21600` | seconds to queue for the lock; `0` = refuse when busy (`--no-wait`) |
| `HEAVY_FREE_WAIT` | `1800` | seconds to wait for free RAM before giving up |
| `HEAVY_AS_FALLBACK` | `1` | use `prlimit --as` when the systemd cap is not enforced |

Pick `HEAVY_MEM` from the WSL limit, leaving room for the agents, shells and page cache that run outside the lock.
With a 22 GB limit, a 12 GB cap leaves 10 GB for everything else. The gate is a floor: for a job you know peaks
higher, set `HEAVY_MIN_FREE_GB` near that peak for that call. A job that needs 20 GB does not fit a 22 GB box shared
with six agents at all; make it smaller (batch it, stream it, downsample) or run it on a machine with the room.

## Gotchas

- **The job inherits the lock.** `heavy` holds the lock on fd 9 and the job inherits it, so the lock stays held until
  the job exits even if the wrapper is killed. A job that spawns a long-lived daemon (an inference server started
  with `&`) passes the fd on too, and the lock is held until the daemon exits. Close it in the daemon's launch
  (`9>&-`) if that is not what you want.
- **Multiple Unix users.** `/tmp` is sticky and world-writable; with `fs.protected_regular` on, one user cannot open
  another user's existing file there with `O_CREAT`, and `heavy` fails to open the lock. Put the lock in a
  group-writable directory instead (`HEAVY_LOCK=/var/lib/heavy/heavy.lock`, directory owned by a shared group).
- **The lock is per kernel.** Jobs started from Windows (a native Blender, a Windows Python) do not see the WSL lock
  but share the host's RAM and GPU. Route them through WSL, or give them their own lock on the Windows side.
- **The cap probe matters.** `systemd-run --user` can succeed and still not enforce `MemoryMax` (cgroup v1 or hybrid
  mode, memory controller not delegated to the user manager). `heavy status` reports which cap is real.
- **Exit 137 is the cap working.** The job died, the VM did not. Lower its memory use or raise `--mem` for that one
  job; do not drop the cap.
- **`MemorySwapMax=0` is deliberate.** A capped job that may swap just moves the pressure to the whole VM's swap
  and slows every agent down before it dies anyway.
