# Graphics, audio and engine overhaul investigation

Date: 2026-12-14
Branch investigated: `graphics-phase1` (code at `444fa57`)
Scope: an extensive presentation overhaul, including whether the engine itself should change.
This is a feasibility and planning document, not an implementation commitment.

## Verdict

- **Graphics:** stay with the 2D simulation and Compatibility renderer, but move from purely
  procedural vector art to a **filmic 2.5D** pipeline. The branch already has the seam for
  albedo/normal/specular sprites and quality tiers; the missing piece is produced art and the
  effect library around it.
- **Audio:** replace the procedural synth with **imported, mixed assets** and a real bus/Voice
  architecture. The current music generator costs about 1.2 ms of main-thread time per frame in
  a spot test, which is a direct gameplay/UI budget cost.
- **Engine:** upgrading Godot **4.7.2 -> 4.8** is viable and low-risk. A clean import, the full
  headless suite and a Compatibility-renderer screenshot all passed under 4.8. Do not change
  engines. Do not jump to a full 3D flight view unless the product becomes desktop-first.

## What exists today

### Graphics

| Item | Current state |
| --- | --- |
| Renderer | GL Compatibility, desktop and mobile |
| Design surface | 1600x900, `canvas_items` stretch, keep-height |
| World | `Node2D` + `Camera2D`; all ships, stations and rocks are procedural `_draw` |
| Art content | 16 portrait/scene SVGs and two shaders; no gameplay textures or audio files |
| Presentation stack | glow, tonemapping, adjustments, vignette, procedural nebula, 2D point lights |
| Quality tiers | `low`, `balanced`, `high`, `auto`; auto resolves high on desktop, balanced on mobile |
| Sprite seam | `VisualAssets` resolves albedo/normal/specular textures, falls back to procedure |
| Archetypes | 6 asteroid families, 12 hull families, 6 station archetypes |
| Measured frame | Sol flight: 1286 draw calls, 66,969 primitives, 1600x900 |
| Capture | screenshot presets and `tools/capture_visuals.ps1` |

The sprite seam is inactive because no assets are shipped. This means the branch already has the
runtime machinery for a texture pipeline; the remaining graphics work is mostly content
production plus VFX and lighting polish.

### Audio

| Item | Current state |
| --- | --- |
| Source | 100% procedural synthesis at 22050 Hz |
| Music | one generator, four-chord loop, combat intensity layer |
| SFX | three shared voices, manually panned by x distance |
| Buses | no bus layout, no limiter, no reverb/delay sends |
| Spatialisation | `play_at` computes volume/pan; no `AudioStreamPlayer2D` |
| Settings | music on/off only; no master/SFX/music volume sliders |
| Assets | none |

The procedural approach keeps the repository small, but it has three structural problems:

1. Music generation runs in `_process` and pushes up to 2048 frames per frame.
2. SFX generation loops thousands of samples synchronously on the caller thread.
3. Three voices causes obvious stealing when weapons, impacts and alarms overlap.

Measured on the graphics branch, Sol flight, 4.7.2, RTX 5070 Ti Laptop:

```text
music on   199.2 fps   process 6.87 ms
music off  214.1 fps   process 5.66 ms
```

That is roughly **1.2 ms/frame** for the music generator alone. Moving music to a streamed asset
removes that from the main thread and is the single highest-value audio change.

## Renderer and engine findings

### Compatibility is the correct baseline

Compatibility is available on old GPUs and low-end Android, including the current 32-bit
`armeabi-v7a` slice. It supports the effects that matter for a 2.5D overhaul:

- glow, tonemapping, adjustments and custom fullscreen-quad post-processing;
- 2D lights and normal/specular-mapped `CanvasTexture` sprites;
- screen and depth textures, SSAA, 2D particles and decals;
- canvas shaders for shields, engine trails, hit flashes and nebula.

It does **not** support 2D MSAA, TAA, FXAA/SMAA, depth of field, HDR 2D, debanding, particle
trails, particle SDF collision, compositor effects or RenderingDevice access. Those absences
rule out a modern 3D-looking pipeline but not a convincing 2.5D one.

### Godot 4.8 proof of concept

Godot 4.8 stable shipped on 2026-12-10. I tested the graphics branch from a clean archive with the
official 4.8 Windows build:

| Check | Result |
| --- | --- |
| `--import` | clean |
| `--selftest` | **1013 / 0**, same as 4.7.2 |
| Compatibility screenshot | `--screenshot --dock` rendered via OpenGL 3.3 on NVIDIA |
| Draw calls / primitives | identical to 4.7.2 |
| Spot FPS | ~193-210 fps, within noise of 4.7.2's ~199-214 |

The 4.8 migration guide reports no GDScript breaking change that this project uses. Relevant
Android changes are CI/export-side (SDK/Gradle layout), not gameplay code. 4.8's graphics
headlines (texture streaming, contact shadows, multi-bounce AO, Trail3D) are 3D/Forward+ or
Mobile features and do not automatically improve this 2D Compatibility renderer.

**Recommendation:** treat 4.8 as a low-risk maintenance upgrade, not as the overhaul. Wait for
4.8.1 before a production release if stability matters, and re-run screenshot comparison and all
three exports on the upgrade branch. No engine replacement.

### Engine alternatives

| Option | Assessment |
| --- | --- |
| Stay on 4.7.2 | Safe, no upside; misses 4.8 fixes and UI theme sounds |
| Upgrade to 4.8 | Recommended; tested clean; update CI pin and export templates |
| Godot 5 | Not released; compatibility-breaking proposals are years out; not a plan |
| Unity/Unreal/other | Full rewrite of GDScript simulation, data, saves, UI and CI; loses web and low-end reach |
| Full 3D flight view | Possible, but a 3-6 month product decision; Forward+ is desktop-only and Mobile raises the Android floor |

## Graphics overhaul options

### Option A: filmic 2.5D (recommended)

Keep the 2D simulation, camera and Compatibility renderer. Replace hero `_draw` visuals with
pre-rendered top-down sprites plus normal/specular maps, then expand lighting and VFX.

- **Ceiling:** convincing physical 2.5D at gameplay zoom.
- **Technical work:** asset import presets, atlas/sprite LOD, light rig, shader/VFX library,
  quality-tier tuning, memory budget, capture-based visual regression.
- **Art work:** hulls, stations, asteroid families, props, engine/weapon FX, nebula backdrops.
- **Engineering:** ~3-5 weeks after the seam (already present).
- **Art:** ~2-4 months for a coherent set.
- **Risk:** medium; reversible through the procedural fallback.

### Option B: full 3D flight view

Move the world to `Node3D`, PBR models, chase/tilted camera, environment lighting.

- **Ceiling:** true photorealism for a 3D game.
- **Engineering:** ~3-6 months; all world positions, ranges, collisions, mining, minimap and
  star-map presentation are 2D today.
- **Platform:** Forward+ desktop-only; Mobile needs Vulkan and would end the 32-bit/low-end slice.
- **Risk:** high; destabilises saves, tests and mobile. A separate vertical slice is the only
  sensible starting point.

### Option C: cinematic vector polish, no photorealism

Keep vector art and deepen lighting, backgrounds, particles and post effects.

- **Engineering:** 1-2 weeks.
- **Art:** minimal.
- **Ceiling:** atmospheric, not physical.
- **Use:** a low-cost bridge if the art budget is not yet approved.

## Audio overhaul plan

### Architecture

1. Add an `default_bus_layout.tres` with **Master, Music, SFX, UI, Ambient** buses.
   Put a limiter on Master, a soft compressor on SFX, and reverb/delay sends for stations and
   combat.
2. Replace the procedural generator with imported assets:
   - music: OGG/Opus stems or loops, preferably `AudioStreamInteractive` layers for ambient,
     travel, combat and docking;
   - SFX: WAV one-shots with `AudioStreamRandomizer` pitch/volume variation;
   - ambience: looped station/hangar/space beds.
3. Use `AudioStreamPlayer2D` for world sounds with real attenuation, or keep a pooled 2D mixer
   with distance/pan curves if voice counts must stay low.
4. Replace the three-voice pool with a per-category voice budget (e.g. 16 SFX, 4 UI, 2 music) and
   priority/stealing rules.
5. Expose Master/Music/SFX/UI/Ambient volume, mute and captions in both menus; persist in
   `Game.settings`.
6. Use 4.8's Control theme sound items for UI clicks/tabs only if the engine upgrade is accepted.

### Content and production

- A 20-30 minute ambient/travel/combat soundtrack is roughly 20-40 MB as OGG/Opus.
- 80-150 SFX one-shots are small; WAV source can be compressed on import.
- Add station/engine/weapon loops and a small set of UI sounds.
- Caption important sounds (alarms, incoming fire, objective cues) for accessibility.
- Acceptance: music main-thread cost below 0.2 ms; no SFX dropouts under combat; no APK above
  the 150 MB budget.

## Recommended phased delivery

| Phase | Scope | Estimate | Exit criteria |
| --- | --- | --- | --- |
| 0. Engine | 4.8 upgrade branch, CI pin, imports, screenshot diff, 3 exports | 2-4 days | 1013/0, visual diff accepted, all exports open |
| 1. Audio foundation | buses, volume/captions settings, imported SFX/music, voice budget | 2-3 weeks | music main-thread cost removed, no dropouts, settings persist |
| 2. Graphics foundation | sprite atlas/LOD, 2D light rig, shield/engine/weapon VFX, particles, quality budgets | 3-5 weeks | steady 60 fps desktop and 30 fps mobile at target settings |
| 3. Art production | hero hulls, stations, rock families, props, backdrops, SFX/music suite | 2-4 months | coherent visual/audio language; no procedural fallback needed on high |
| 4. Optional 3D | separate `Node3D` flight vertical slice | 3-6 months | only if desktop-first is approved |

## Budgets and acceptance

| Metric | Target |
| --- | --- |
| Desktop | 60 fps at 1600x900 |
| Mobile | 30 fps minimum on the reference phone |
| Draw calls | no regression against the current ~1.3k in Sol flight |
| Texture memory | under 256 MB on the low tier |
| APK | under ~150 MB |
| Audio main-thread | under 0.2 ms for music mixing |
| Regression | 1013 headless checks stay green; screenshot comparison reviewed per release |

## Decision points

1. Is the target premium 2.5D or true 3D photorealism?
2. Must the current low-end/32-bit Android slice stay supported?
3. Is there an art and audio production budget, or must everything remain procedural?
4. Is the 4.8 maintenance upgrade approved now, or held for 4.8.1?
5. Should audio use Godot's built-in interactive streams, or add FMOD/Wwise as a GDExtension?

The recommended answer to 1-3 is: premium 2.5D, keep mobile, and fund a focused hero-asset pass.
If 1 becomes "true 3D", stop and plan a separate product slice rather than growing this branch.
