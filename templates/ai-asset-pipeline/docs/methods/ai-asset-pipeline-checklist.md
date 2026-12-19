# AI asset pipeline: per-asset checklist

Copy this into the asset's status file and tick it as you go. Reasons for each line are in
`docs/methods/ai-asset-pipeline.md`.

## Kickoff (once per project)
- [ ] Working branch pushed; tools folder with a README and the stage list; `.scratch/` and outputs ignored
- [ ] Owners named per stage; `status/orchestrator.md` and one `status/<agent>.md` each
- [ ] Class templates for the asset classes in scope; spec rows with real dimensions per class
- [ ] `QA.md` with numeric rows; gate script; fixed review cameras; viewer page
- [ ] Heavy-job wrapper and lock on the shared box; timeouts; rented-lane script with the idle guard
- [ ] `untracked-tools-audit.sh` in the check-in routine

## Design
- [ ] Seed prompt states intent and realism, not an item list; camera, lighting and no-logo constraints explicit
- [ ] Seed approved; any later edit changes only the feature asked for
- [ ] Every real brand, badge, emblem and logo replaced with our marks

## Views
- [ ] 8 anchors from the seed in one chat: front, FL 3/4, left, RL 3/4, rear, RR 3/4, right, FR 3/4
- [ ] Same lens, height, distance and studio in all 8; lights off; bare object, matte grey
- [ ] Glass covered in opaque matte green film
- [ ] Both ends present head-on

## Video (optional)
- [ ] Each clip pinned between two adjacent anchors (start and end frame)
- [ ] Short intent prompt: one direction, constant speed, fixed lens, one continuous take
- [ ] Frame-by-frame check: no dissolve (cut the clip at the first one), no drift from the anchors, no real logos

## Fit
- [ ] frames, masks (BiRefNet), cameras (VGGT, mirrored frames if under ~200°), fit with symmetry prior, mirror, normals, eval
- [ ] Silhouette: IoU >= 0.985, edge < 1.5 px
- [ ] Ends gate: both ends seen within ±30° in real frames; front matches the seed's front
- [ ] Dims gate: scaled to the spec row, each dimension within 3%

## Rebuild
- [ ] Class template warped on by landmarks; surfaces faired (under 0.5 mm deviation, zebra monotone)
- [ ] Panels with 3-5 mm shut lines, step under 1 mm, no sag
- [ ] Closures as separate parts, pivots on the real hinge lines; glass edges one curve each
- [ ] Lamps and inserts flush within 1 mm, even 3-5 mm gap
- [ ] Moving assemblies built (wheels, suspension with a load path); nothing floating
- [ ] Interior from real construction; no clipping at rest or through closure swing
- [ ] One texture set; flat albedo per zone; paint normals from the clean surface only
- [ ] Left and right match

## Rig
- [ ] Wheels spin and steer; suspension bump and droop
- [ ] Every closure opens about its real axis to its real limit
- [ ] Full-travel sweep: 0 contacts, clearances met; parts moved rigidly only

## QA and handoff
- [ ] Every QA row PASS with numbers; contact sheet made
- [ ] Viewer loads the asset with the rig live
- [ ] Reported as done, in the viewer, only now
- [ ] Tools committed; outputs ignored; needed-later data stored with a pointer
