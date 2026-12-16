# Graphics, audio and engine overhaul investigation

Date: 2026-12-14
Branch: `graphics-phase1`
Status: direction decided

## Decisions (2026-12-14)

| Question | Decision |
| --- | --- |
| Visual target | **True 3D** |
| Mobile | **Drop Android** |
| Art budget | **None** |
| Engine | **Upgrade** (Godot 4.8) |
| Audio middleware | **FMOD** selected |

These choices replace the earlier recommendation of a mobile-compatible 2.5D treatment. They
move the branch to a desktop-only 3D track, and they have hard consequences:

- Windows and Linux are the only targets.
- Forward+ becomes the baseline renderer; the 32-bit/low-end Android slice no longer constrains
  lighting, post-processing, texture memory or content size.
- Without an art budget, the first 3D pass can only be **procedural/low-poly placeholder art**.
  True 3D geometry is achievable in code; photoreal or production-quality 3D still needs models,
  materials and animation work. This plan keeps that distinction explicit.
- FMOD and Wwise are both viable, but they are middleware, not content. They add an SDK,
  bank-authoring pipeline, platform binaries and licensing review. **FMOD is selected** for the
  first integration; Wwise is not part of the initial scope.

## What exists today

### Graphics

| Item | Current state |
| --- | --- |
| Renderer before this change | GL Compatibility |
| World | `Node2D` + `Camera2D`; all ships, stations and rocks are procedural `_draw` |
| Art content | 16 portrait/scene SVGs and two shaders; no gameplay textures or 3D models |
| Presentation | glow, tonemapping, adjustments, vignette, procedural nebula, 2D point lights |
| Quality tiers | `low`, `balanced`, `high`, `auto` |
| Sprite seam | albedo/normal/specular resolver with procedural fallback |
| Measured frame | Sol flight: 1286 draw calls, 66,969 primitives at 1600x900 |
| 3D precedent | `factory_iso_view.gd` already renders an orthographic 3D factory with procedural meshes |

### Audio

| Item | Current state |
| --- | --- |
| Source | 100% procedural synthesis at 22,050 Hz |
| Music | one generator, four-chord loop, combat intensity layer |
| SFX | three shared voices, manual distance/pan |
| Buses | no bus layout, limiter or effects |
| Settings | music on/off only |
| Assets | none |

Spot measurement on the graphics branch, Sol flight, 4.7.2:

```text
music on   199.2 fps   process 6.87 ms
music off  214.1 fps   process 5.66 ms
```

The generator costs about **1.2 ms/frame** on the main thread and is a real budget cost.

## Engine upgrade: Godot 4.8

Godot 4.8 stable shipped on 2026-12-10. The branch is now pinned to 4.8 and Forward+.

### Proof of concept

Tested against a clean archive with the official 4.8 Windows build:

| Check | Result |
| --- | --- |
| 4.8 `--import` | clean |
| 4.8 Compatibility `--selftest` | 1054 / 0 at the 4.8 cutover (1201 / 0 now) |
| 4.8 Forward+ `--selftest` | 1054 / 0 at the 4.8 cutover (1201 / 0 now) |
| Compatibility `--screenshot --dock` | rendered via OpenGL 3.3 |
| Forward+ `--screenshot --dock` | rendered via Vulkan 1.4 |
| Draw calls / primitives | identical to 4.7.2 |
| Spot FPS | ~193-210 vs 4.7.2 ~199-214 |

The 4.8 migration guide reports no GDScript-breaking change this project uses. Android/Gradle
changes are irrelevant now that Android is dropped.

### Renderer choice

Forward+ is the correct desktop baseline because:

- it provides HDR, MSAA/TAA, SSAO/SSIL, DOF, volumetric fog, contact shadows and texture streaming;
- it supports the full 3D material and lighting pipeline a true 3D view needs;
- there is no mobile or web target to preserve.

Windows/Linux require Vulkan, D3D12 or Metal. Godot 4.8 can fall back to Compatibility if the
RenderingDevice is unavailable; that is a fallback, not the target quality.

## True 3D: architecture options

### Option 1 - full 3D simulation

Replace `Vector2` world state with `Vector3`, add six-degree-of-freedom flight, 3D collisions,
3D asteroid fields, station geometry, 3D AI steering, 3D minimap/star-map projections and
network state changes.

- **Genuinely 3D gameplay**, not a 3D skin.
- **Engineering:** ~3-6 months.
- **Risk:** high; touches saves, combat, mining, contracts, tests, multiplayer and UI.
- **Art:** without a budget, only procedural low-poly meshes are possible.

### Option 2 - 3D presentation over the existing planar simulation (selected first)

Keep the 2D simulation, AI, economy, saves and network model. Add a `Node3D` presentation layer
that mirrors the 2D world into 3D:

- positions map `(x, y) -> (x, 0, y)`;
- ships, asteroids and stations become procedural 3D meshes (or imported assets later);
- a 3D chase/tilted camera, directional star light, PBR materials, engine/weapon VFX;
- the 2D HUD, minimap and economy remain authoritative.

This gives a true 3D-rendered flight view quickly while keeping gameplay stable. It is the
recommended first milestone. It is not yet 3D gameplay: the ship still moves on a plane.

### Option 3 - promote the planar 3D view to full 3D later

Once Option 2 is playable and visually accepted, add pitch/roll/yaw and 3D collision/movement
system by system, with the 2D controller retained as a fallback. This is the least risky path
from "3D looks" to "3D plays".

## Graphics direction with no art budget

The code can generate:

- low-poly hulls, station modules and asteroid meshes from `ArrayMesh`/CSG;
- PBR materials with metallic/roughness and emissive accents;
- procedural greebles, engine plumes, weapon trails, shield shells and explosion particles;
- a starfield/environment, directional light, SSAO/glow and contact shadows;
- camera shake and a proper 3D chase camera.

The ceiling is a clean, readable low-poly 3D style. Photorealism is not a code-only outcome.
If a later art budget appears, imported glTF models/materials replace the procedural meshes
through the same asset seam.

## Audio: FMOD (placeholder pass in branch)

Selected: **FMOD**.

- lighter Godot integration and GDExtension surface than Wwise;
- free Indie licence under the current revenue/development-budget threshold (verify before
  shipping);
- event/bank workflow covers adaptive music, parameters, spatialisers, buses and snapshots;
- Wwise remains the alternative if its authoring workflow or platform licence is already in use.

Current integration:

1. `addons/fmod` ships the `utopia-rise/fmod-gdextension` 6.1.0 build (FMOD 2.03.06 runtime),
   pruned to Windows/Linux x86_64. It loads on Godot 4.8.
2. `scripts/autoloads/audio.gd` is the semantic audio service. Gameplay still calls kinds such as
   `pulse`, `missile`, `explosion`, `scan`, `mining` and `station`; the service maps them to FMOD
   event paths and falls back to the procedural generator if the extension or banks are missing.
3. `audio/fmod/Orebound` is the FMOD Studio project (authored with 2.03.16). It builds 21 events
   (including the warp spool event) into `Master`, `SFX`, `Music`, `UI` and `Ambient` banks
   under `assets/audio/fmod/banks/Desktop`.
4. Positional events use the ship's planar position mirrored into the 3D scene. The engine loop
   follows ship speed; mining, station ambience and nearby-anomaly hum are looping positional
   beds; explore/combat music crossfade on `Game.in_combat`.
5. The FMOD logo is shown at startup and the FMOD/Firelight credit is in the pause-menu **CREDITS**
   panel, as required by the licence.
6. `tools/fmod/build_banks.ps1` regenerates the placeholder WAVs, rewrites the project and builds
   the banks. Built banks are committed so CI and players do not need FMOD Studio.

Still to do: mixer volume settings/captions in the options UI, snapshots for docked/combat states,
production music/SFX, and a Linux audio-device smoke test. Production audio remains a content
cost even though the middleware itself is free at this scale.

## Phase 1 initial 3D spike (in branch)

`scripts/world/flight3d_view.gd` now mirrors the planar world into a `Node3D` scene:

- the supplied AI ship lineup was processed into `assets/art3d/ships/ship_pack.glb`
  (17 ships, centered, +X forward, simplified to 25%, shared texture) and is used for the
  player, combat and NPC ships through `ShipModelLibrary`;
- the supplied pirate/faction lineup became `faction_pack.glb` (19 ships); pirates use
  S/M/L/XL models and Concord/Freeholder/Syndicate patrols and escorts use faction models;
- the supplied environment scene became `env_pack.glb` (16 objects) for stations, asteroid
  fields, logistics haulers, anomalies and signal buoys;
- the stage 2 procedural hull delivery became 16 per-hull GLBs under `assets/art3d/hulls/`
  (S/M/L/XL player hulls with three LODs, 2K PBR textures and convex collision hulls stripped at
  load), plus `ferrous_a/b/c` asteroids under `assets/art3d/asteroids/` and `nav_buoy.glb` under
  `assets/art3d/props/`; `ShipModelLibrary` loads the matching hull by ship id and
  `PropModelLibrary` uses the ferrous rocks for iron-family ores and the buoy for beacons;
- the 3D mining view renders its focused asteroid as a destructible voxel body with ore-coloured
  patches; pixel art is limited to that view, while the rest of the 3D scene keeps its models;
- procedural player hull, NPC/combat hulls, low-poly asteroid spheres, station ring/modules,
  anomalies and cargo pods;
- star, planets, starfield, directional light, SSAO/glow/ACES tonemapping in Forward+;
- chase camera that tracks the existing 2D ship position/rotation;
- `--flight3d` CLI flag and a **VIEW: 2D/3D** toggle in the main and pause menus;
- the 2D simulation, saves, combat, mining and networking remain authoritative.

Limitations of the spike: movement is still planar, there is no 3D collision or 6DOF control,
asteroid/NPC meshes are placeholders, mining/docking overlays are still 2D, and the 3D scene is
not mirrored to other multiplayer clients.

## Project Adam alignment follow-up (2026-12-15)

Four follow-up phases landed on `graphics-phase1` while keeping the true-3D desktop-only
Forward+ target and the procedural/AI asset budget:

1. **NPC corporations and crews** (`scripts/services/corporation_service.gd`,
   `scripts/world/corp_miner_ship.gd`, Corporation station tab): funded player corporation,
   three upgrade levels, rotating named applicants with portraits, combat styles, personalities
   and salary negotiation, fighter/miner XP and morale, pay demands and departures, spare-hull
   assignment and permanent hull loss, independent miner deliveries and pirate ambushes.
   Corporation data stays local per player in multiplayer.
2. **Exploration, pirates and factions** (`Rustjaw Gangs` / `Hollow Syndicate`): territory
   sales taxes shown separately and deducted from net sale proceeds, fixed risk-banded
   exploration sites with depth-scaled payouts, deterministic host-seed pirate outposts,
   new pirate enemy archetypes, and hostile contact identification gating health bars.
3. **Warp overhaul**: spool (~2 s), tunnel (~1.2 s) and arrival phases with a full-screen
   warped-star overlay, 3D backdrop warp pulses, live arrival distance HUD, 3000-simulation-
   unit exit offset, autopilot/portal/station integration and a new FMOD `WarpSpool` event.
4. **Maps, cargo windows and drone rings**: star/system/local map visual overhaul, standalone
   desktop Cargo & Storage window (grid/list, icons, tooltips, drag-drop, persisted rect),
   and extraction-cycle progress rings on 2D and 3D mining drones.

Dedicated headless coverage was added for all four phases; the suite is now **1201 checks,
0 failures**. Existing feedback that remains open is production art/audio, full 6DOF 3D
simulation, and a non-LAN authoritative movement model.

## Stage 3/4 asset catalog integration (2026-12-16)

The individually authored procedural model catalog (16 player hulls, 14 NPC/faction/
civilian/logistics ships, 18 asteroids across six families, six station types, outpost,
mining platform, jump gate, seven anomaly models, three cargo pods, claim beacon, nav buoy
and five debris pieces) is loaded by `ShipModelLibrary` and `PropModelLibrary` through
`assets/art3d/{hulls,asteroids,ships,props,debris,stations,structures,anomalies}`. All
models carry LOD nodes with visibility ranges applied at load, embedded PBR textures and
convex collision proxies stripped from presentation copies. The legacy merged AI packs
remain fallbacks only. `Flight3DView` mirrors the new station, structure, anomaly, cargo,
beacon, debris and deployed-platform visuals, while mining-voxel colours sample the new
asteroid families. The catalog's 13 VFX textures are stored under `assets/art3d/vfx/`;
its 80-file audio pack is left for a later FMOD integration pass.

## Recommended phased plan

| Phase | Scope | Estimate | Exit criteria |
| --- | --- | --- | --- |
| 0. Platform | 4.8 pin, Forward+, remove Android/APK, desktop CI/release, docs | 2-4 days | 1201/0, Windows/Linux exports, Forward+ screenshot |
| 1. 3D presentation spike | Sol-only `Node3D` mirror: ship, station, rocks, camera, light; **initial version now in branch** | 2-4 weeks | playable 3D-rendered flight with unchanged 2D simulation and saves |
| 2. 3D content/runtime | all systems, LOD, instancing, particles, shield/weapon VFX, performance budgets | 3-6 weeks | 60 fps desktop at target settings, no gameplay regressions |
| 3. Audio middleware | FMOD extension, semantic audio service, 20-event placeholder banks, buses; **initial version now in branch** | 2-4 weeks | no procedural main-thread cost, no dropouts, middleware fallback |
| 4. Full 3D gameplay | 6DOF controls, 3D collisions, AI, mining, networking, UI projections | 3-6 months | only after spike and art direction are accepted |
| 5. Production art/audio | imported models, materials, animation, soundtrack, SFX | art-bound | replaces procedural placeholders |

## Platform and build changes

- `project.godot` features `4.8`, renderer `forward_plus`; mobile renderer is no longer a target.
- Android export preset removed; nightly/weekly builds only Windows and Linux.
- `docs/MOBILE.md` archived for the main 2D branch.
- CI installs Godot 4.8 and templates; release notes no longer mention APKs.
- Windows/Linux only; no web target because Forward+ cannot run there.

## Budgets and acceptance

| Metric | Target |
| --- | --- |
| Desktop | 60 fps at 1600x900 on the reference desktop |
| Draw calls | no regression against the current ~1.3k in Sol flight without instancing |
| Texture memory | fit within 2 GB VRAM at high; 1 GB at low |
| Build size | monitor Windows/Linux package growth; no mobile ceiling |
| Audio main-thread | under 0.2 ms for music/mixer |
| Regression | 1201 headless checks stay green; screenshot comparison per milestone |

## Open decisions

1. **Placeholder art:** confirm low-poly procedural art is acceptable until a budget exists.
2. **Desktop platforms:** Windows and Linux only, or add macOS later?
3. ~~**FMOD SDK access:**~~ Resolved: FMOD Studio is installed, the Indie licence is approved, and the 20-event placeholder bank set is authored and committed.
