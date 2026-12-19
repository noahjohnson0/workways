# AGENTS.md snippet: AI asset pipeline

Paste the block below into the `## Rules` section of the `AGENTS.md` of a repo that builds
3D assets from generative images. It is the short form of `docs/methods/ai-asset-pipeline.md`;
`docs/methods/ai-asset-pipeline-checklist.md` is the per-asset checklist.

```markdown
### Generative assets

- Image prompts state intent and the realism bar ("a real, in-service X"), not an item list.
  Match the seed's shapes; replace every real brand, badge and logo with our own marks.
  A one-feature edit changes only that feature.
- Anchor views come from the seed in one chat: the 8 canonical angles, glass covered in
  opaque matte green film, bare object first (accessories are separate parts).
- Video is optional and always pinned: start and end frame from adjacent anchors, short
  intent prompts, one direction, fixed lens. Check every clip frame by frame; cut at the
  first dissolve.
- The fit passes its gates before any rebuild: silhouette IoU >= 0.985 and edge < 1.5 px,
  both ends seen head-on (mirroring fills a side, never an end), dims within 3% of a real spec row.
- The fit is the target shape, not the asset. Rebuild from class templates: fair surfaces,
  3-5 mm shut lines, closures on real hinge axes, flush lamps, real interior, one texture set.
  Never bake normal detail or colour from the fit onto paint.
- Rig clearances are checked through full travel, not at rest. Fix clearance by moving the
  right part, never by warping the body.
- Report an asset only when every QA row passes; show it in the viewer. Intermediates
  (seeds, clips, passes) are for agents to review, not the reviewer.
- One owner per stage per asset. Ask the owner in `status/<agent>.md`; never stop or
  overwrite another agent's job or output folder.
- Heavy jobs: `timeout <N>m heavy <cmd>` (one lock, a memory cap). Rented GPU boxes run
  the idle auto-destroy guard.
- Commit your tool changes after each working step (see commit-as-you-build).
```
