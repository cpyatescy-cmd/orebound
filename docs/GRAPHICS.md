# Graphics direction investigation: toward photorealism

> **Superseded:** on 2026-12-14 the project chose true 3D, dropped Android and selected
> Forward+ on desktop. See [GRAPHICS_AUDIO_OVERHAUL.md](GRAPHICS_AUDIO_OVERHAUL.md). This page is
> retained as the original 2.5D feasibility study.

An engineering and production assessment of moving Orebound's look closer to
photorealism. This is a feasibility study, not a commitment: the recommended path
is staged so the game stays playable and shippable after every step.

## Verdict in one paragraph

Orebound currently renders **nothing but unshaded 2D vector primitives drawn in
GDScript**. There are no gameplay textures, no shaders, no 2D lights and no 3D
flight view. Photorealism is therefore not an engine setting to switch on; it is a
new art pipeline plus a new presentation layer. The realistic target for this
codebase is **"filmic 2.5D"** - pre-rendered 3D assets shown as 2D sprites with
PBR-derived normal/specular maps, real 2D lighting, and a post-processing pass.
That can look convincingly physical at the game's gameplay zoom while keeping the
existing 2D simulation, saves and mobile builds. True 3D photorealism is possible
but is a different production effort and conflicts with the current
low-end-Android support target.

## What the game renders today

| Area | Current state | Evidence |
| --- | --- | --- |
| Renderer | GL Compatibility on desktop and mobile | `project.godot` `renderer/rendering_method` |
| World view | `Node2D` + `Camera2D`, zoom 0.62, 1600x900 design surface | `scripts/world/main.gd` `_spawn_ship` |
| Visuals | 648 `draw_*` calls across 22 scripts, all procedural | `ship.gd` 107, `station.gd` 90, `mining_view.gd` 66 |
| Materials | Flat color fills, lines and polygons; no textures | `asteroid.gd`, `station.gd`, `ship.gd` |
| Lighting | None. Face shading is faked with darkened/lightened colors | `cosmetics.gd`, `station.gd` |
| Shaders | None in the repository | no `*.gdshader` files |
| Textures | Only 16 dialogue SVGs (`assets/portraits`, `assets/scenes`) | `assets/` |
| 3D | One isolated isometric factory view (orthographic `Camera3D`, box meshes) | `scripts/ui/factory_iso_view.gd` |
| Post-processing | None; MSAA 2D is disabled and unsupported under Compatibility | `project.godot` `msaa_2d=0` |
| Scale | 8 systems, 416 catalogued asteroids (~50-60 per system) + generated frontier | `data/systems.json` |
| Targets | Windows, Linux, Android (`armeabi-v7a` + `arm64`) | `export_presets.cfg`, `docs/MOBILE.md` |

Two facts matter most:

1. **The mobile renderer choice is deliberate.** `docs/MOBILE.md` states GL
   Compatibility is used for the widest phone range.
   Forcing Forward+ or Mobile globally would drop that.
2. **There is already a working 3D subsystem** (`factory_iso_view.gd`), so 3D in
   this project is proven, just not used for the flight view.

## What "photorealistic" actually requires

Five pillars, in order of cost:

1. **Surface detail** - albedo, normal, roughness, metalness and AO maps, or
   equivalent 3D PBR materials. This is where photorealism is won or lost.
2. **Lighting** - one dominant directional light, ambient fill, local practicals
   (station, engines, weapons) and contact shadows.
3. **Post-processing** - bloom/glow, tone mapping, color grading, depth of field,
   temporal or multisample anti-aliasing, subtle lens/aberration effects.
4. **Asset fidelity** - high-resolution meshes or pre-renders with correct
   silhouettes, greebles and material breakup. Procedural geometry cannot fake
   this past a certain size on screen.
5. **Composition** - nebula backdrops, atmosphere, parallax and scale cues.

Pillars 1 and 4 are **art production**, not programming. The engine work is
comparatively small. Budget accordingly.

## Hard constraints

- **Compatibility renderer limits**: no 2D MSAA, no HDR 2D viewport, no depth of
  field, no decals, no debanding, no compositor post-effects, no SDFGI/SSIL. Glow,
  tonemapping, 2D lights, normal/specular maps and 3D SSAO *are* available.
- **Android reach**: the APK still ships a 32-bit `armeabi-v7a` slice, so the
  baseline includes older low-end GPUs and limited VRAM.
- **Canvas-stretch UI**: visuals are authored on a 1600x900 surface and scaled, so
  texture density has to be set for that reference, not native 4K.
- **Current file sizes**: Windows build 105.5 MB, APK 51.2 MB. A 4K PBR texture set
  per hero asset would multiply this quickly.
- **Headless tests**: the suite never renders. Any visual change must keep the
  procedural path available as a fallback so tests and low-end tiers still run.

## Options

### Option A - Filmic 2.5D (recommended)

Keep the 2D simulation and camera. Replace the `_draw` visuals of hero objects
with pre-rendered top-down sprite sets (albedo + normal + specular/roughness)
generated from 3D models in Blender, then light them with real 2D lights.

- **Ceiling**: convincing "physical" 2.5D - close to photoreal at gameplay zoom,
  not at a static screenshot's full resolution.
- **Engineering**: ~3-5 weeks. A visual abstraction layer, sprite/CanvasTexture
  loading with fallback, a lighting rig, quality tiers and settings UI.
- **Art**: ~2-4 months for a coherent set (every player hull, the station types,
  3-4 asteroid families, props, nebula backdrops, weapon/engine FX). This dominates
  the cost.
- **Performance**: likely *better* CPU-side than today. Replacing hundreds of
  per-frame `draw_*` calls with textured quads cuts draw submission cost; 2D
  lights and larger textures add GPU cost.
- **Mobile**: works under Compatibility. Normal/specular maps, `CanvasModulate`
  and `PointLight2D` are all supported, so one art set serves desktop and phones.
- **Risks**: art direction consistency, texture memory on low-end phones, APK size.

### Option B - Full 3D flight view

Port the world to `Node3D`: PBR ship/station/asteroid models, tilted top-down or
chase camera, HDR environment, SSAO/SSIL and volumetric fog on Forward+.

- **Ceiling**: true photorealism.
- **Engineering**: ~3-6 months. World positions, ranges, collisions, mining view,
  minimap, star map and every visual script are 2D today.
- **Art**: a full 3D production, plus rigging and LOD work.
- **Platforms**: Forward+ is desktop-only in practice; mobile would need the Mobile
  renderer and Vulkan, which ends support for the current 32-bit/low-end slice.
- **Risks**: highest. Readability of a top-down 3D space game is a real design
  problem, and the port is invasive enough to destabilise saves and tests.

### Option C - Cinematic vector upgrade (no photorealism)

Keep the vector art, add layered gradients, glow, vignette, chromatic aberration,
2D lights, a nebula backdrop and better palettes.

- **Ceiling**: stylish and atmospheric, explicitly *not* photorealistic.
- **Engineering**: ~1-2 weeks.
- **Art**: minimal, procedural.
- **Value**: large perceived improvement per hour, and a good phase 0 that de-risks
  the lighting and post stack Option A needs.

## Comparison

| | C: cinematic vector | A: filmic 2.5D | B: full 3D |
| --- | --- | --- | --- |
| Photoreal ceiling | None | Moderate-high | High |
| Engineering | 1-2 weeks | 3-5 weeks | 3-6 months |
| Art production | Days | Months | Many months |
| Keeps 2D simulation/saves | Yes | Yes | No |
| Keeps low-end Android | Yes | Yes | No |
| Reversible | Yes | Yes (asset fallback) | Hard |
| Risk | Low | Medium | High |

## Recommended plan

Ship **C as phase 0**, then build **A** behind a visual policy. Treat **B** as a
separate product decision, not an incremental step.

### Phase 0 - Lighting and post stack (1-2 weeks) - shipped in this fork

1. Add a `VisualQuality` setting (Low / Balanced / High) with a `Quality` autoload,
   defaulting by platform, stored in `settings` only - never in saves.
2. Add a `CanvasModulate` ambient base and one `DirectionalLight2D` per system,
   tinted by the star. Add `PointLight2D` for stations and engine plumes.
3. Add glow and tonemapping through a `WorldEnvironment`; verify under
   Compatibility on Android before enabling by default.
4. Add parallax nebula/planet layers behind the existing `Starfield` so the
   background is no longer flat black.
5. Acceptance: 60 fps desktop / 30 fps minimum on the reference phone, no change to
   headless tests.

### Phase 1 - Visual seam (2-3 weeks) - shipped in this fork

1. Split simulation from presentation: keep `ship.gd` physics/state, extract
   `ShipView` with `apply_state()`, `set_thrust()`, `flash_hit()`.
   Do the same for stations and asteroids.
2. Add `assets/visuals/<id>/` with `albedo.png`, `normal.png`, `specular.png`.
   Load through one resolver that **falls back to the procedural `_draw` path when
   an asset is missing or the quality tier is Low**. This keeps tests, web and
   low-end devices working.
3. Add a screenshot capture script for manual visual regression per release.
4. Acceptance: identical gameplay and suite results with assets present or absent.

### Phase 2 - Hero asset pass (art-bound)

1. Model and pre-render each player hull top-down at 2x the on-screen size.
2. Add normal and specular maps (Blender bake or Laigter).
3. Cover stations, then 3-4 asteroid families, then props and FX.
4. Acceptance: hero ships and stations read as solid objects under a moving light,
   with contact shadows and specular highlights.

### Phase 3 - Optional realism polish

- Heat-haze and engine plume distortion via canvas shaders.
- Screen-space dust, debris and light shafts.
- If the project ever moves to desktop-first, evaluate Forward+ for TAA and DOF.

## Phase 0 implemented in this fork

Branch `graphics-phase0` in an isolated worktree ships the first slice. Production
`main` is untouched.

- `scripts/autoloads/visuals.gd` owns the presentation stack and the quality tiers.
- A `WorldEnvironment` in canvas-background mode adds glow, tonemapping and colour
  grading without HDR 2D, which the Compatibility renderer does not support.
- `scripts/world/nebula_backdrop.gd` plus `assets/shaders/nebula.gdshader` draw a
  noise-based nebula with camera parallax; no image assets are used.
- `assets/shaders/vignette.gdshader` adds a soft cinema vignette below the HUD.
- `starfield.gd` now varies stellar colours, brightens the field and gives bright
  stars a soft halo.
- `PointLight2D` practicals light stations and the ship engine plume.
- `VISUALS: AUTO/HIGH/BALANCED/LOW` is available in the main and pause menus and
  is stored in `Game.settings`. Auto resolves to high on desktop and balanced on
  mobile; low restores the original flat look.
- Headless runs skip the whole stack, so the test suite stays deterministic.

This is still vector art: there are no textures, normal maps or pre-rendered
models yet. The next step is Phase 1, splitting simulation from presentation so
those assets can be dropped in without touching gameplay.

## Phase 1 implemented in this fork

Branch `graphics-phase1` (same isolated worktree) splits presentation from
simulation for the three hero object types and adds the asset seam.

- `scripts/world/views/unit_view.gd` owns the optional `Sprite2D` and
  `CanvasTexture` (albedo + normal + specular).
- `ship_view.gd`, `station_view.gd` and `asteroid_view.gd` now hold all drawing
  code. `Ship`, `Station` and `Asteroid` keep physics, economy, mining and save
  state and push a small state dictionary to their view.
- `scripts/services/visual_assets.gd` resolves
  `res://assets/visuals/<kind>/<id>/{albedo,normal,specular}.png`, caches sets and
  returns an empty set when art is absent. No art is shipped, so sprite mode is
  currently inactive and every object draws exactly as before.
- Sprites are enabled on `balanced` and `high`; `low` always uses procedural art.
- Gameplay overlays stay procedural: shield ring, weapon flash, ore patches,
  volatile warnings, burst rings and the station docking envelope.
- `--belt` joins the screenshot presets, and
  `tools/capture_visuals.ps1` captures flight/belt/station/factory/menu into
  `docs/visuals/` for manual regression checks.
- Tests cover resolver fallback, CanvasTexture construction and the ship view
  switching to sprite art when a set is present, then falling back without it.

Authoring conventions and folder layout live in `assets/visuals/README.md`.
What remains is art production: model and pre-render each hull, station and rock
family, bake normal/specular maps, and drop the folders in.

## Reference art pass

The supplied concept boards are used as **reference**, not as textures: they are
multi-object boards with labels and a presentation background, so they cannot be
dropped in as sprites. The procedural art was rebuilt to match their silhouettes,
palettes and detail language.

### Asteroids (six families)

Family is derived from the dominant ore in `AsteroidView.family_for()`:

| Family | Ores | Look |
| --- | --- | --- |
| iron-nickel | hematite, pentlandite, coal, fallback | grey rock, rust blooms, dark pits |
| copper/pyrite | chalcopyrite, copper | brown rock, orange veins, green oxidation |
| bauxite | bauxite | red-pink rock with pale plates |
| titanium/platinum | ilmenite, rutile, platinum, iridium, chromite, cobalt | dark rock, bright silver veins |
| crystalline ice/lithium | ice, methane_ice, lithium, quartz | pale blue rock, glowing crystals |
| exotic core | resonance_crystal, rare_earth | dark green rock, pulsing green seams |

### Ships (six hulls, six pirate variants)

`scripts/world/views/hull_art.gd` draws all twelve families top-down at a
canonical scale. `data/ships.json` maps each hull to a `visual`:

- Apex recon scout (`scout`): Kestrel.
- Valiant escort corvette (`corvette`): Wayfarer, Vanguard.
- Horizon survey vessel (`survey`): Odyssey, all prospectors.
- Titan destroyer (`destroyer`): Sovereign, Bastion, Dreadnought.
- Atlas freighter (`freighter`): Mule, Hauler, Freighter, Leviathan.
- Sirius frigate (`frigate`): Wraith.

Pirates are assigned by size: Stinger (S), Cutthroat (M), Ravager (L),
Bloodhound (XL). Faction NPCs reuse the player families by role, and logistics
haulers use the Atlas freighter.

### Stations (six archetypes)

`data/systems.json` now gives every station a `visual`:

- `transit`: hubs and commerce stations.
- `bastion`: listening posts and security hubs.
- `refinery`: mining stations.
- `research`: relay and survey stations.
- `habitat`: frontier commons and player outposts.
- `shipyard`: the Vega Foundry.

All six archetypes are exercised by the current systems. The docking envelope,
status lights and damage markers stay procedural on top of every layout.

### Capture presets

`--hub` frames a station, `--combat` spawns one of each pirate size class,
`--gallery` stages all six station archetypes, and `--ships` lines up one hull
per size class. All four are wired into `tools/capture_visuals.ps1`.

Station views render at **110%** of their original art size for scale; the
docking envelope is compensated so the gameplay docking radius is unchanged.
Hull data scales now span S 0.78 to XL 2.25-2.35.

## Budgets to hold

| Budget | Target |
| --- | --- |
| Desktop frame rate | 60 fps at 1600x900 |
| Mobile frame rate | 30 fps minimum, 60 where possible |
| APK size | stay under ~150 MB |
| Texture memory | under ~256 MB on the low tier |
| Hero sprite density | 2x final on-screen pixels, mipmapped |
| Draw calls | no regression versus current 648 primitives |

## What would change the recommendation

- **If desktop-only becomes acceptable**, Option B's mobile constraint disappears
  and full 3D becomes viable.
- **If an artist/model source is available** (commissioned or a licensed pack),
  Option A's timeline collapses and the ceiling rises.
- **If the visual identity must stay vector**, Phase 0 alone is the correct answer
  and photorealism should be dropped as a goal.

## Decision points

1. Is the goal *photorealistic* specifically, or *more atmospheric and premium*?
2. Must low-end Android stay supported?
3. Is there an art budget or asset source, or must everything stay procedural?
4. Is a 2.5D look acceptable, or is 3D required regardless of platform cost?
