# AI asset pipeline: generative images to rigged, game-ready hard-surface assets

The method for turning an image model's design into a real 3D game asset that moves: a design seed, consistent anchor views, optional pinned video, a fitted mesh, a rebuild as a constructed asset, a rig, and a numeric QA gate. It was worked out building photoreal, fully rigged game cars with about 10 agents in parallel, and it applies to any hard-surface asset with real construction: vehicles, weapons, machines, appliances, furniture, props with moving parts.

Every gotcha below names the failure that taught it.

## The shape of it

```
seed image ─► anchor views ─► (optional) pinned clips ─► frames
   │                                                       │
   │            masks ─► cameras ─► fit ─► mirror ─► normals ─► eval + gates
   │                                                       │
   └─ the shape to match ──────────► rebuild as a constructed asset
                                     (fair surfaces, panels, closures, parts,
                                      interior, materials, one texture set)
                                                           │
                                     rig ─► QA gate ─► viewer ─► done
```

The scan is a measuring instrument, not the asset. The image model decides the design; the fit measures it in 3D; the rebuild makes something a game can ship, built the way the real object is built.

## 1. Design seed (image model)

Use an image model (Gemini's image model, "Nano Banana") to make the design: one hero image of the asset in a neutral studio.

- **Prompt the intent and the realism bar, not an item list.** An itemised interior prompt (rifle rack, partition, laptop, ...) gave a movie-prop cabin with two long guns between the seats; real cruisers keep long guns in the trunk. The prompt "a real, in-service modern patrol car, the way an actual department's upfitter equips it, after a year of daily use, not a movie prop" came back far more realistic, with details nobody listed (dash cam, radar head, console, wear). Keep camera, lighting and no-logo constraints explicit; leave the content to the model's knowledge of the real thing.
- **Reference, not trace, but match the shape.** Matching the seed's shapes closely is the quality strategy. Don't tell agents to restyle away from it.
- **Replace every real brand.** Badges, grille emblems, wheel-centre caps, tyre sidewall text, lamp-lens markings, screen UI: all of them become your own fictional marks. Video models drift toward real products (clips turned into recognisable real cars, real logos appeared), so the scan for real marques runs in the QA gate, not by eye once.
- **Edits are minimal.** When asked to change one feature ("make the headlights more aggressive"), change only that feature and keep the rest of the design. A full aggressive front redo was rejected; the reviewer wanted the old front with only the headlamp's wrap changed.

## 2. Anchor views

From the seed, in the same image-model chat (so it keeps the same object), edit out the **8 canonical views**: front, front-left 3/4, left side, rear-left 3/4, rear, rear-right 3/4, right side, front-right 3/4. Same lens, height and distance, same studio, all lights off.

- **Opaque matte film on all glass.** Windows get a flat, opaque matte green film. See-through glass let the cabin and the far side leak into every silhouette and fit; green beat black in a side-by-side test (black merges with tyres, trim and shadow).
- **Bare object first.** Strip accessories (light bars, push bars, antennas, livery) and paint it matte light grey. Accessories are modelled as separate parts later, and the bare body doubles as the civilian variant.
- **Check both ends are covered before anything else.** A van fitted from a clip that only ran rear to passenger side grew a second rear, with taillamps at both ends. Mirroring can fill a side, never an end.

For a fit, 8 stills are thin. Either add video (next step) or generate more stills between the anchors.

## 3. Optional: pinned video between anchors

Video gives the dense views a solver wants, but only if it is pinned.

- **Pin both ends.** Make each clip between two adjacent anchors with the start and end frames given (Google Flow / Veo "frames to video"). Single-anchor 8 s clips drifted into real products and hard-cut. A request for a full 360 in one clip made the model cut or dissolve to the end view.
- **Short intent prompts.** "Turntable capture of this exact object, unchanged, camera orbits at constant speed, height and distance, one direction, one continuous take, fixed lens." Long negative lists did not help.
- **One direction.** Asked to "start straight at the front" from a 3/4 image, the camera swung to the front and back again; a solve over a reversal is ambiguous.
- **Fixed lens.** A drifting focal length forces per-frame camera refinement and the fit gets worse.
- **Check drift frame by frame.** Tile frames around every jump (`ffmpeg -i v.mp4 -vf "select='between(n,A,B)',scale=320:-1,tile=6x4" -frames:v 1 out.jpg`). Cut the clip at the first dissolve: frames after a cross-fade poison the camera solve. A hard single-frame cut can stay; a dissolve cannot. Check each clip's end frame against its anchor too.
- **Elevated orbits constrain width.** A low orbit of one side solved about 12% too narrow (the cameras compress depth). An orbit about 30° above sees the roof and both shoulders. Add mirrored copies of the frames for the unseen side when the object is symmetric.

## 4. Conversion to mesh

Stages, each a separate command that reads the previous stage's output:

| Stage | Tool | Output |
|---|---|---|
| frames | ffmpeg, dissolve detection | `frames/NNNN.png`, the usable range |
| masks | BiRefNet (background removal) | `masks/NNNN.png` |
| cameras | VGGT (feed-forward camera solve) on every Nth frame, plus mirrored frames when under ~200° | `cameras.npz` (extrinsics, intrinsics) |
| fit | silhouette fit from a visual hull, with a symmetry prior | `fit.ply` |
| mirror | keep the side the video saw, mirror it onto the other | `fit-sym.ply` |
| normals | monocular normals (MoGe-2), refit with normal supervision | smooth panels, real creases, at ~0.3 px silhouette cost |
| eval | reproject over all frames | IoU, edge px error |

Gates, all numeric, all before any rebuild work:

- **Silhouette**: IoU at least 0.985 and mean edge error under 1.5 px over the solved frames.
- **Ends gate**: the real (unmirrored) frames see both ends within ±30° of head-on and tail-on; the fitted front matches the seed's front view (IoU over 0.8 after width-normalising); no taillamp colour at the fitted front.
- **Dims gate**: scale the fit to a real spec row (for a car: wheelbase sets the scale, then overall length, width, height, track, ground clearance, wheel and tyre size against the class's real reference vehicles, each within 3%). The fit is scale-free; a real spec is the only scale there is.

## 5. Rebuild as a constructed asset

The raw fit is lumpy, has no panels, no gaps, no hinges and no inside. Do not ship it and do not decimate it into the asset. Rebuild the asset the way the real thing is built, with the fit as the target shape.

- **Class templates and fairing.** Keep a template per asset class (sedan, van, pickup; or rifle, pistol; or chair, cabinet) with its panel layout and construction. Warp the template onto the fit by landmarks, then fair the surfaces: low-pass smooth held to the video's silhouette rims. Class-A panels deviate under 0.5 mm from a smooth fit; zebra stripes on black paint stay monotone.
- **Panels and shut lines.** Real panels with 3-5 mm shut lines, never trenches. Steps between panels under 1 mm, no sag near the edge. Sunken seams where fenders met the body were the first thing a reviewer saw.
- **Closures on real hinges.** Doors, hood, trunk (or a breech, a lid, a drawer) are separate parts with their pivot on the real hinge line and the real axis. Glass edges are one smooth curve each.
- **Lamps and inserts flush.** Lamp lenses sit in their openings with an even 3-5 mm gap, flush within 1 mm, no visible cavity. The same goes for any insert: screens, vents, grilles.
- **Moving assemblies built for real.** Wheels with tyres, rims, brakes, suspension with a load path to the body. Nothing floats: every component touches its parent within 1 mm.
- **Interior from real construction.** Build the inside from how the real object is built (seat frames, dash structure, door cards), not from what the camera saw through glass. Nothing clips through the skin at rest or through any closure's swing.
- **Materials, one texture set.** Flat albedo per paint zone, one texture set for the asset (a hero car got one 4096 set; a 2048 set at 1024 px/m cannot cover a whole photoreal car).
- **No normal-map detail baked from the fit onto paint.** Projective bakes of the noisy fit put the scan's lumps back into the paint as normal detail, and baking video colour put studio lighting into the albedo (hood and pillars darker and blotchier than the doors). Paint normals come from the clean rebuilt surface only; albedo is flat per zone.
- **Left and right match.** A symmetric object is built from one side and mirrored. A local fix on one side only (a left-only tail lamp dent) is a defect.

## 6. Rig

- Wheels spin and steer; suspension has full bump and droop travel.
- Every closure opens about its real hinge axis to its real limit.
- **Clearances through full travel, not at rest.** Sweep every joint over its range (steering lock times bump and droop; each closure open to shut) and check contacts: 20 mm cabin, 10 mm at the front arch, 0 contacts for closures. A rig that passed a structural check at rest still had tyres in the arch liners at droop.
- Fix clearance by moving the right part (the liner, the arch), never by warping the body. Every assembled part is its source file moved rigidly, within 1.5 mm.

## 7. QA gate and viewer

Every piece of reviewer feedback becomes a gate row with a number. Write the rows in a committed `QA.md`; the gate (`asset_qa.py <asset.glb> --ref <work dir>`) writes a PASS/FAIL report with numbers and a contact sheet of fixed review renders.

Example rows (thresholds from the car work):

| Row | Check | Pass |
|---|---|---|
| Smoothness | deviation from a smooth fit per class-A panel; zebra on black paint | under 0.5 mm; monotone |
| Faceting | shading-normal angle between neighbour faces | under 3% of edges over 20°, except marked hard edges |
| Gaps | profile across every shut line | 3-5 mm wide, step under 1 mm, sag under 0.5 mm |
| Lamps | gap around every lamp, lens flush | even 3-5 mm, flush within 1 mm |
| Flipped faces | faces facing away from stored normals or all neighbours, folded or doubled faces | 0 over 1 mm² |
| Symmetry | left against mirrored right | within 1 mm |
| Floating parts | connected components away from their parent | 0 over 1 mm |
| Clearance | full rig sweep, BVH contact | 0 contacts; 20 mm cabin, 10 mm arch |
| Silhouette | IoU and edge over all reference frames | IoU at least 0.985, edge under 1.5 px |
| Dims | overall dimensions against the spec row | each within 3% |
| Brands | text and badge scan against real marques | 0 hits |
| Albedo | texels off their zone's flat colours | under 0.2% |
| Budget | triangles per LOD, LODs and collision present | within budget |

Plus fixed review renders, same cameras for every asset: the views a person checks (3/4s, sides, ends, top, underside, every closure open, close-ups of the places reviewers complained about, black-paint zebra, night lighting). Dark backgrounds only.

The **viewer** is a three.js (WebGPU) page that loads the assembled `.glb` with the rig live: orbit, open every closure, steer, sweep suspension, toggle lights. It is where a person does the final review.

**Report an asset only when every row passes.** The reviewer wants "asset done", shown in the viewer, not seeds, clips or intermediate passes. Agents review the intermediates themselves, including the brand check. Relay only blockers that need the person.

## 8. Compute

Fits, normals, bakes and renders are heavy, and several agents start them at once.

- **One heavy-job lock and a memory cap per job** on a shared box. Several agents each starting heavy jobs took down a shared WSL GPU box four times in one day: one 11-20 GB Python OOM inside `init.scope` stopped the whole VM. A diagnostic `trimesh.load` of the full asset without `skip_materials=True` decoded every embedded texture and hit 20 GB on its own. See the `shared-box-oom` cluster for the wrapper (`heavy <cmd>`), `OOMPolicy=continue`, earlyoom and the watchdog.
- **Every heavy job gets a timeout.** A hung QA job held the GPU lock for over 5 minutes and stalled every agent. `timeout 30m heavy <cmd>` for QA and renders, longer for builds.
- **Never delete a folder another job may be in.** A rebuild doing `rm -rf out && mkdir out` killed a QA job mid-run (`getcwd` FileNotFoundError). Jobs run from the tool root with paths as arguments; rebuilds write a new folder and swap it in (`mv tmp out`).
- **Rented GPU lanes for parallel fits.** The front-end stages (frames to eval) are self-contained, so they run one asset per rented GPU box: push spec and refs, run, pull the work dir back, and let the shared box run the later stages.
- **Idle auto-destroy.** Every rented box runs an on-box guard that destroys it after 30 idle minutes (GPU memory in use, not utilisation, which some hosts report as 100% when idle), waits longer if results are not pulled yet, and stops the box if the key may not destroy it. A watchdog on the main machine does the same from outside.

## 9. Multi-agent orchestration

- **One owner per stage per asset.** Body, wheels, exterior, lamps, interior, materials, rig and QA each have one agent. Two drivers on the same asset overwrite each other: a batch loop rebuilt two cars from the frame stage without the body owner's class fairing, and on one of them without the `--first-view rear` flag, so its frame came out backwards and the body work was lost.
- **Status files.** `status/<agent>.md` per agent, newest entry at the top, plus `status/orchestrator.md` for rules every agent follows. A request to another agent goes at the top of that agent's file. Rules announced there are fleet-wide: one reviewer note on one asset applies to every asset.
- **Never stop or overwrite another agent's job.** Ask its owner, or the orchestrator, in the status files.
- **One driver.** A single entry point (`make_asset.py run <id> [--from S] [--to S] [--only S]`) runs the stages in order with a state file per asset; a stage reruns when forced or when an input finished after it. A spec can adopt an existing stage output (sha256-pinned) so a hand-built result is reproducible.
- **Commit as you build.** The car pipeline's 161 tool files sat untracked in a `.scratch/` worktree for days. See the `commit-as-you-build` cluster: tools committed by their owner after each working step, outputs ignored, `untracked-tools-audit.sh` at every check-in.

## Gotchas index

| Gotcha | What happened |
|---|---|
| Item-list prompts | movie-prop result with impossible contents |
| Unpinned video | drifted into real products and real logos, hard cuts |
| 360 in one clip | cut or dissolve to the end view |
| Camera bounce | swung front and back; ambiguous solve |
| Dissolve frames | frames after a cross-fade poison the solve |
| One end unseen | fit grew a second rear |
| Low one-sided orbit | 12% too narrow |
| See-through glass | cabin and far side in every silhouette |
| Baking the fit onto paint | scan lumps back as normal detail; lighting in albedo |
| Rest-pose clearance only | tyres in the liners at droop |
| Full redesign for a one-feature ask | rejected; keep the rest of the design |
| Two drivers on one asset | body work overwritten, frame backwards |
| Unscoped heavy jobs | shared VM killed by one OOM |
| `rm -rf` a live output | another job's cwd vanished |
| Untracked tooling | whole pipeline one cleanup from gone |
