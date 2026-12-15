# Pixel-art conversion investigation

Status: **decision applied — pixel art is limited to the 3D mining view.**

The project did not convert ships, stations, asteroids or props outside mining to
pixel art. Instead, `scripts/world/mining_voxel_asteroid.gd` renders the focused
asteroid inside the 3D mining view as a destructible 3D pixel/voxel body, with
ore patches coloured from their patch data. The rest of this document remains as
the background investigation that led to that decision.

The question was whether Orebound should move from the imported AI 3D models
(ships, pirates, stations, asteroids, props) to generated pixel art.

## Short answer

Yes, it is technically straightforward, and the codebase already has an
unused sprite seam for the 2D view. The main decision is not whether pixel art
can be generated, but whether Orebound keeps the true-3D camera:

| Path | Keeps 3D camera? | Main cost | Main risk |
| --- | --- | --- | --- |
| **A. 2D pixel-art presentation** | No | Generate sprites + pixel-perfect camera | Abandons the 3D overhaul |
| **B. Pixel sprites as 2.5D billboards/flat quads in the 3D view** | Yes | Sprite generator + new 3D sprite factory + pixel VFX | Perspective shimmer and sorting |
| **C. Pixelation shader on current 3D models** | Yes | Shader + low-res render target | Keeps the weak AI silhouettes; does not solve the model-quality complaint |
| **D. AI-generated pixel art** | Either | Art generation and cleanup | Inconsistent style, scale and angle; hard to regenerate |

Recommended sequence:

1. **Spike** a small generated pixel-art set (Kestrel, one pirate, one rock, one
   station) and preview it in both the 2D view and the 3D view as sprites.
2. If the look holds, pick **A** if simplicity and visual coherence matter most,
   or **B** if the 3D camera, starfield, planets and beams must stay.
3. Do not use **C**: the existing textures are already the weak point; pixelating
   the same meshes keeps the 35.5 MB of GLBs and the silhouettes that prompted
   this investigation.

## What is in the repository today

### 3D presentation

`scripts/world/flight3d_view.gd` mirrors the planar simulation into Node3D:

- `assets/art3d/ships/ship_pack.glb` — 10.1 MB, 17 player/NPC hulls, 1.48M source tris
- `assets/art3d/ships/faction_pack.glb` — 10.3 MB, 19 pirate/faction hulls, 1.49M source tris
- `assets/art3d/environment/env_pack.glb` — 11.1 MB, 16 objects (stations, asteroids, haulers, beacon, anomaly), 1.47M source tris
- `assets/art3d/hulls/*.glb` — 16 stage 2 procedural player hulls (S/M/L/XL), three LODs each, 2K PBR textures
- `assets/art3d/asteroids/ferrous_*.glb` — three ferrous asteroid variants; `assets/art3d/props/nav_buoy.glb` — beacon buoy
- stage 1 packs are three GLBs with one 2048² texture each; stage 2 source files, previews and the generator live under `tools/art/orebound_stage2/`
- `ShipModelLibrary` / `PropModelLibrary` duplicate meshes and materials per instance for filtering
- `Flight3DView` builds separate Node3D scenes for ships, stations, asteroids, anomalies, cargo, logistics, signals and portals, plus hand-written weapon beams and explosions

The meshes are already simplified to 25% of the source triangles. The remaining
complaints about the Kestrel and pirate hulls are texture resolution, silhouette
quality and small on-screen size, not a missing import setting.

### Existing 2D sprite seam

The 2D presentation was already designed for optional sprite art:

- `scripts/services/visual_assets.gd` resolves
  `assets/visuals/ships/<ship_id>/albedo.png` (+ optional `normal.png`,
  `specular.png`), `assets/visuals/stations/<tier>/`, and
  `assets/visuals/asteroids/<ore_id>/` (fallback `asteroids/rock`).
- `scripts/world/views/unit_view.gd` lazily swaps in a `Sprite2D`.
- `ShipView`, `StationView` and `AsteroidView` already have a
  `sprite_ready` path. `assets/visuals/` is currently empty except its README.
- Art convention is top-down, +X forward, **8 px per world unit**.

### Gaps in the existing seam

- `VisualAssets`/`UnitView` only cover the player ship, stations and small
  asteroids. Combat ships, NPC ships, large asteroids, logistics ships,
  anomalies, signal nodes and jump portals draw directly in their own `_draw()`.
- `UnitView` hardcodes `TEXTURE_FILTER_LINEAR_WITH_MIPMAPS`, which is right for
  pre-rendered vector art but wrong for pixel art.
- The `low` visual-quality tier always disables sprites.
- The 2D camera uses non-integer zoom (roughly `0.62`–`0.75`).
- The 3D view has no sprite path at all; every category is a 3D model or
  procedural mesh.

There is useful source art to build from: `scripts/world/views/hull_art.gd`,
`ship_view.gd`, `station_view.gd` and `asteroid_view.gd` already encode the 16
player hull silhouettes, station archetypes and asteroid families as vector
drawing code.

## Generation options

### 1. Rasterize the existing 2D procedural art (best first choice)

Run the existing `HullArt` / `ShipView` / `StationView` / `AsteroidView` draw
code into an offscreen viewport at a small size, quantize to a limited palette,
add a 1 px outline, and save PNGs into `assets/visuals/`.

Pros:

- original Orebound art, no external model or image licence issue;
- all 16 player hulls, station looks and rock families already exist;
- deterministic and scriptable; regenerate any time;
- consistent top-down +X orientation by construction.

Cons:

- the 2D drawings are smooth/anti-aliased vector art; the generator needs a
  palette/outline pass to make them read as deliberate pixel art;
- enemy/pirate/NPC silhouettes currently draw simple triangles in
  `combat_ship.gd`/`npc_ship.gd` and would need a small set of new designs
  (or borrow the 3D silhouettes via option 2).

### 2. Render the existing 3D GLBs to low-resolution sprites

Use an orthographic camera in an offscreen SubViewport, render each ship at
64–128 px, optionally from 8 yaw angles, then downscale/quantize/add outline.

Pros:

- keeps the current 3D silhouettes and proportions;
- automatic for the 60+ existing variants;
- produces a consistent pixel palette even though the source textures are noisy.

Cons:

- inherits the AI model shapes the user is unhappy with;
- 8-direction ship sheets are more frames to generate and integrate than one
  top-down sprite;
- needs careful transparent-background and lighting setup.

### 3. AI-generated pixel art

Possible for a hero ship, but poor as the primary pipeline: keeping 60+ sprites
consistent in scale, palette, forward direction and style is manual work, and
the result is harder to regenerate when a hull changes.

## Technical shape in Godot

### Path A — 2D pixel-art presentation

1. Generate sprites into `assets/visuals/...` (layout already supported).
2. Change `UnitView.ensure_sprite` to use `TEXTURE_FILTER_NEAREST`, and stop
   disabling sprites on `low` quality (or make pixel art the low-tier art).
3. Extend the same sprite seam to `combat_ship.gd`, `npc_ship.gd`,
   `large_asteroid.gd`, `logistics_ship.gd`, `anomaly.gd`, `signal_node.gd` and
   `jump_portal.gd`.
4. Make the world pixel-perfect: render the 2D world at e.g. **800×450** in a
   `SubViewport`, upscale ×2 with nearest filtering to 1600×900, and keep HUD
   text/panels at full resolution. Alternatively snap `Camera2D` to integer
   pixels and use integer zoom steps.
5. Convert weapon flashes, mining beams and engine exhaust to small sprite-sheet
   effects if the smooth vector effects clash with the pixels.

This is the lowest-risk route and the easiest look to make coherent. It does
retire the Node3D flight presentation.

### Path B — 2.5D pixel sprites inside the 3D view

Keep `Flight3DView`'s camera, starfield, planets, lights, beams and explosions,
but replace model meshes with quads carrying pixel textures:

- **Ships:** flat top-down quads laid on the XZ flight plane, rotated with the
  ship. The chase camera then sees them foreshortened like the 2D game. This
  preserves heading and avoids billboard popping.
- **Stations, rocks, props:** billboard or flat quads. For multiple rock
  silhouettes use several sprite variants and scale by radius.
- **Materials:** unshaded `StandardMaterial3D` with `TEXTURE_FILTER_NEAREST`,
  alpha scissor (`ALPHA_SCISSOR` / `ALPHA_CUT_DISCARD`) to avoid transparency
  sorting problems, plus a dark ellipse/quad shadow on the plane.
- **Depth:** keep the same `lift` offsets and depth ordering already used by
  `_sync_category`.
- **Animation:** 2-frame engine flicker/thrust and explosion sprite sheets;
  keep the existing 3D beam helper or replace it with pixel beam quads.
- **Pixel grid:** because the camera moves and zooms in perspective, nearest
  sprites can shimmer. Mitigate with fixed-ish texel densities, mipmaps
  disabled, integer camera zoom steps, or a low-res 3D viewport upscaled nearest
  (e.g. 800×450 → 1600×900).
- **Mining view:** replace the current orthographic 3D asteroid focus with the
  pixel sprite renderer, or keep the existing 2D mining view with a pixel rock
  and patch overlay.

This keeps what the 3D spike added (depth, camera, starfield, planets, beams)
while replacing the part that looks worst. It is a **2.5D presentation**: the
simulation is planar anyway, so no gameplay logic changes.

### Path C — pixelate the existing 3D models

Render the 3D view into a low-resolution SubViewport, quantize colours and
upscale nearest. Fast to prototype (roughly 1–2 days), but:

- texture artifacts become palette noise;
- model silhouettes stay the same;
- 35.5 MB of GLBs and the per-instance mesh handling remain;
- it does not deliver the crisp hand-authored pixel-art look.

Useful only as a quick stylistic comparison, not as the conversion.

## Asset and performance estimate

| Item | Current 3D | Pixel sprites |
| --- | --- | --- |
| Unique ship hulls | 17 + 19 GLB nodes | ~16 player + ~10 faction/pirate + ~4 civilian |
| Stations | 16 env nodes mapped to 9 roles | 4–9 station sprites |
| Asteroids | 7 rock variants | 7 sprites (or 1 base + palette swaps per ore) |
| Props | 3 haulers, buoy, anomaly, portal | 6–8 sprites |
| File size | 35.5 MB GLBs | estimated under 2–4 MB of PNG atlases |
| Geometry cost | thousands to ~20k tris per ship/rock | two triangles per sprite |
| Draw calls | one or more per model instance | atlas/material batches; asteroids can be `MultiMesh` |

Approximate initial frame counts: 60–90 one-view sprites, or 250–400 frames if
ships get 8-direction sheets. At 64–128 px per frame this is small and fast to
load.

## Effort estimates

| Scope | Engine work | Art generation / tuning | Total |
| --- | --- | --- | --- |
| **A. Full 2D pixel art** | 2–3 days (filter, seams, pixel-perfect camera) | 2–4 days (generator + palette/outline pass) | **4–7 days** |
| **B. 3D view with pixel sprites** | 4–6 days (sprite factory, quads/billboards, shadows, VFX, mining) | 3–5 days (same generator, atlas + direction frames) | **1.5–2 weeks** |
| **C. 3D pixelation shader** | 1–2 days | 0.5 day | **2–3 days** |
| **D. Hand/AI pixel art** | same as A or B | art-bound, weeks | not recommended as primary |

Estimates assume existing agent/tool workflow and no external art budget. The
first spike should be much smaller: one ship, one rock, one station.

## Recommendation

**Run a 2-day spike before committing to a full conversion.**

Spike scope:

1. Generate 64–96 px sprites for the Kestrel, `Wraith`, one pirate hull, one
   asteroid and the hub station from the existing 2D drawing code.
2. Preview them:
   - in the 2D view at 800×450 → nearest ×2 upscale, and
   - in `Flight3DView` as flat/billboard quads with nearest filtering and blob
     shadows.
3. Capture side-by-side screenshots with the current 3D models.
4. Decide between **A** and **B** based on the screenshots, not on the pipeline
   theory.

If the 3D camera is still valuable, choose **B**; it preserves the 3D
presentation and makes the visual complaint go away. If visual coherence and
delivery speed matter more, choose **A**: the 2D view is already built for this
and the simulation is planar.

## Relevant files

- `scripts/world/flight3d_view.gd` — current 3D model scene and procedural VFX
- `scripts/services/ship_model_library.gd`, `prop_model_library.gd` — GLB loading/mapping
- `scripts/services/visual_assets.gd` — existing 2D sprite resolver
- `scripts/world/views/unit_view.gd`, `ship_view.gd`, `station_view.gd`, `asteroid_view.gd`, `hull_art.gd` — source 2D art and sprite seam
- `scripts/world/combat_ship.gd`, `npc_ship.gd`, `large_asteroid.gd`, `logistics_ship.gd`, `anomaly.gd`, `signal_node.gd`, `jump_portal.gd` — 2D drawing paths still without a sprite seam
- `assets/art3d/` — current GLB packs
- `assets/visuals/README.md` — existing sprite asset conventions
- `project.godot` — Forward+, MSAA/anisotropic settings; texture filter defaults are separate for 2D
