## Heavy jobs on this box

- Several agents share this machine. A guest OOM restarts the whole WSL VM and kills every job and tmux session.
- Run every heavy job through `scripts/heavy`, GPU or CPU-only: renders, training, inference servers, reconstruction,
  segmentation, fitting, big builds. Never start one directly, and never two at once.
  `scripts/heavy --name <what> -- <cmd>`
- `scripts/heavy status` before starting: who holds the lock, how much RAM is free.
- Exit 75 means the lock or the memory never came free; wait or ask, do not bypass it. Exit 137 means the job hit its
  memory cap; make it smaller, do not remove the cap.
- Long jobs: `setsid nohup`, split into stages that write a done-marker, so a restart resumes instead of redoing work.
- If `wsl` returns `E_UNEXPECTED`, the host watchdog (`scripts/wsl-watchdog.ps1`) restarts WSL within a few minutes;
  if it does not, run `scripts/wsl-recover.ps1` on the host (elevated). Then resume from checkpoints.
- After an unexplained restart, check `journalctl -b -1 | grep oom-kill` before blaming anything else.
