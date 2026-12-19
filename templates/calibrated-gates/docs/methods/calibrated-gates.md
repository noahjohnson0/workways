# Calibrated gates

Automated QA gates decide when agents stop working on something. A badly set gate can keep agents busy for days on a target nobody wanted, or let something ship that a person would reject. These rules come from a multi-agent game-asset push: 22 days, about 200 agent-hours, zero assets passing the gate.

## 1. Calibrate on an approved exemplar before the gate can fail anything

Before a gate row runs against new work, score an asset the human has already approved (the "this looks incredible" one).

- If the approved asset fails the row, the row is wrong, not the asset. Set the limit at the approved asset's spread (p90) plus a small margin, per part class.
- Record the evidence next to the limit: which exemplar, its score, the date, and who approved it.
- Re-check whenever the row's formula changes. A changed formula with old limits counts as a new, uncalibrated gate.

What it cost to skip this: a "lumpy panels" row failed every car for about 54 agent-hours. Its limit changed three times, and roughly 80 trial skins were scored against it. Nobody scored the approved hero car against it. That car failed it too.

## 2. The gate must measure what the reviewer judges

If a human or a blind model reviewer has the final say, track gate-pass vs reviewer-yes as a pair.

- Gate passes and the reviewer says no, more than twice in a row: stop iterating on the asset. Turn the reviewer's named faults into gate rows, then go on.
- Rule out the review setup first. Several "faults" turned out to be camera placement, not geometry.
- Agents tend to loop on small tweaks between reviews, so cap the loop: N builds without a new pass means escalate.

What it cost: a car interior passed all 12 gate rows while blind reviews said no 24 times in a row, across about 190 builds.

## 3. Feel needs a scripted manoeuvre suite in real-world bands

Feel covers driving, aiming, movement and camera. For any change to it, "it connects and doesn't crash" proves nothing.

- Drive the real simulation step through the client's own input path: digital keys as the client sends them, at frame rate, with the client's filtering. Synthetic analog inputs hide the keyboard problem.
- Script the standard manoeuvres. For a car that's 0-100, braking from 100, steady turns at three speeds, power-on turns, lane change, lift-off mid-corner, coast and handbrake.
- Assert published real-world bands: acceleration and stopping-distance specs, lateral g at most about 0.9, bounded slip and yaw, no spin unless the move asks for one. Print each run as a table so the human can read it without playing.
- Specs follow real in-service equipment (drive layout, gearbox, power), with a source cited for every number in the code.

What it cost: the first realistic-physics preview spun on throttle plus steer within seconds, because the only test was a connection smoke test.

## 4. Live knobs for anything tuned by eye or feel

Anything judged by eye or feel gets sliders (a dev panel or viewer controls) that apply without a rebuild, plus a save that writes the values back to the source the code reads. A saved tune must still pass the suite from section 3. This beat every prompt-and-rebuild loop in the same project.

## 5. Watch for stalled agents

Count an agent waiting on an approval prompt, a permission dialog or a folder-trust dialog as an outage, not as progress.

- Poll every agent's state, and alert after 10 minutes waiting on a prompt.
- Give agents commands that auto-approve: script files instead of heredocs over ssh, and read-only commands where possible.
- Log the stall time (agent, minutes, cause) next to the work's other metrics, so the next audit can see it.

What it cost: two agents sat about an hour each on a single "Run this command?" prompt, during a timed bake-off.

## Checklist for a new gate row

- [ ] Scored on the approved exemplar, and passes it
- [ ] Limit and evidence recorded together
- [ ] Paired with the reviewer's verdict, with an escalation rule
- [ ] Feel rows driven through the real input path, in real-world bands
- [ ] Tunable knobs exist for the quantities being judged
