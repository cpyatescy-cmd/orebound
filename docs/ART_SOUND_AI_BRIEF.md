# AI art and audio production brief

This is the production statement for an AI art/audio agent building the asset set for the
desktop 3D overhaul of Orebound. It is written as an executable brief: follow the requirements,
produce importable files, and submit a manifest. Do not stop at concept descriptions.

## 0. Statement to give the AI

> You are the original art and sound production partner for **Orebound**, a desktop 3D space
> mining, refining and factory sandbox built in **Godot 4.8 with the Forward+ renderer** for
> Windows and Linux. Android, mobile and web are out of scope.
>
> Produce a coherent **grounded industrial science-fiction** asset set: low-poly-to-mid-poly
> hard-surface ships, stations, asteroids, props, environment pieces, VFX textures and
> interactive audio. The visual target is readable, functional, slightly worn industrial
> hardware under a single strong star light, not cartoon, not neon cyberpunk, not photoreal
> imitation. Every asset must be original and free of third-party IP, logos, text, trademarks
> or recognizable copyrighted designs.
>
> Deliver **importable glTF 2.0 binary (`.glb`) models with PBR metallic-roughness materials**
> and **production-ready WAV/OGG audio stems and one-shots**. Include three LODs for hero
> ships/stations, simple collision proxies, a JSON manifest, and a short technical report.
> Respect the naming, scale, orientation, triangle, texture and loudness limits below.
>
> Work in the priority order in section 9. The first vertical slice must be visually and
> sonically coherent before expanding the catalog. Do not modify gameplay code; deliver assets
> and manifest for integration. Generated assets must be suitable for a commercial game and
> must not copy any existing franchise, film, game or artist.

## 1. Product and platform context

| Item | Requirement |
| --- | --- |
| Engine | Godot 4.8, Forward+ |
| Platforms | Windows and Linux desktop |
| Camera | 3D chase camera, roughly 40-80 m from the ship at gameplay zoom |
| Design surface | 1600x900 reference, 1080p minimum |
| Performance target | 60 fps on a mid-range 2020 desktop GPU |
| Gameplay view | Ships are 20-120 px long at normal zoom; silhouettes must read at that size |
| Art direction | Functional industrial sci-fi; used, repaired, practical |
| Audio direction | Diegetic industrial ambience, restrained synth score, weighty mechanical SFX |

## 2. Visual language

### Palette

- Deep space: near-black blue `#02040a`, cold steel `#354455`, warm star white `#fff0d2`.
- **Concord Mining Guild:** clean white/light grey hulls, cyan `#4fd1ff` accents, blue glass,
  orderly panels and visible safety rails.
- **Freeholder Collective:** rust, ochre, faded green `#6ee7a8`, mixed replacement panels,
  exposed pipes, welded repairs.
- **Cinder Syndicate:** charcoal, crimson/amber `#ffcf6b`, angular armor, brass/copper details,
  hidden weapon bays.
- Hazards: amber/orange; hostile warning red `#ff6b6b`; energy/engine cyan-white or orange.
- Avoid rainbow neon, purple cyberpunk gradients, clean Apple-style white, cartoon outlines.

### Form and material

- Hard-surface, chunky, readable modules. Oversized engines, radiators, cargo racks, sensors and
  docking arms. Asymmetry is welcome if the silhouette remains clear.
- Materials: painted metal, brushed steel, ceramic thermal tiles, rubber seals, dirty glass,
  exposed wiring, scorch marks, micrometeor pits, grease and rust streaks.
- Wear is concentrated on edges, hatches, engine bells and docking contact points. Do not cover
  the whole surface in noise.
- One strong directional star light, dark ambient fill, emissive engines/windows/signals, strong
  rim highlights. No baked lighting, no painted shadows, no fake specular highlights.
- No text, logos, flags, serial numbers or readable labels on textures. Use abstract panel marks.

## 3. Model technical specification

### Units, axes and pivots

- 1 Godot unit = 1 meter.
- **+X is forward, +Y is up, +Z is right** (Godot convention). Model ships facing +X.
- Origin at the visual center / center of mass.
- Station origin at the docking axis. Docking arms and ring center must align with local origin.
- Asteroid origin at geometric center. Cargo pod origin at center.
- Apply all transforms before export. No negative scale. No hidden parent transforms.
- Triangulated, manifold meshes. No n-gons, no non-manifold edges, no zero-area faces.
- Separate moving parts (turrets, bay doors, radiators) into named child nodes only when useful.
- No animation or rigging unless explicitly requested. Static hard-surface models only.
- Include a low-cost collision proxy named `<id>_col`, usually a convex hull or a few boxes.

### Scale targets (bounding box, meters)

| Class | Length / diameter |
| --- | --- |
| S ship | 5-7 m long |
| M ship | 9-13 m |
| L ship | 18-26 m |
| XL ship | 30-46 m |
| Pirate S/M/L/XL | 0.8x / 1.0x / 1.5x / 2.0x the player class |
| Cargo pod | 1.6-2.4 m |
| Mining platform | 18-28 m across |
| Station hub / commerce | 180-320 m diameter |
| Outpost / mining station | 90-160 m |
| Small asteroid | 8-30 m radius |
| Large asteroid | 60-180 m radius |

The runtime may normalize scale, but preserve relative proportions and a sensible pivot.

### Triangle budgets

| Asset | LOD0 | LOD1 | LOD2 |
| --- | --- | --- | --- |
| S player ship | 8k-14k | 4k-7k | 1.5k-3k |
| M player ship | 12k-20k | 6k-10k | 2k-4k |
| L player ship | 20k-32k | 9k-15k | 3k-6k |
| XL player ship | 30k-48k | 14k-22k | 5k-9k |
| NPC/pirate ship | 5k-16k | 2.5k-8k | 1k-3k |
| Station archetype | 30k-70k | 15k-35k | 6k-14k |
| Outpost / platform | 15k-30k | 8k-15k | 3k-6k |
| Asteroid | 2k-6k | 1k-3k | 400-1.2k |
| Cargo pod / buoy | 500-1500 | 250-700 | - |

Total visible scene budget at high quality: under ~1.5M triangles. Prefer shared trim sheets
and material reuse over unique 4K textures.

### UVs and textures

- Non-overlapping UVs in 0-1 space for unique parts. Trim-sheet/repeating tiles allowed for
  generic hull plating but must be clearly separated in the manifest.
- Texture sets: **base color (sRGB), normal (linear), metallic-roughness/ORM (linear),
  emissive (sRGB, optional), ambient occlusion (linear, optional)**.
- Sizes: 2K for hero ships/stations, 1K for NPC/props/asteroids, 512 for small props.
- Power-of-two dimensions. No text/watermarks. No baked lighting in base color.
- Normal maps use OpenGL/Godot convention (+Y up). No inverted green channels.
- Emissive strength stays readable under Forward+ glow; no full-white bloom bombs.
- Glass only where structurally justified; use opaque/masked panels for most windows.

## 4. Model catalog

### Player ships (16 unique ids)

| id | name | class | size | visual family |
| --- | --- | --- | --- | --- |
| `kestrel` | Kestrel-7 Surveyor | general | S | scout |
| `wayfarer` | Wayfarer Courier | general | M | corvette |
| `odyssey` | Odyssey Long-Range | general | L | survey |
| `sovereign` | Sovereign Flagship | general | XL | destroyer |
| `wraith` | Wraith Interceptor | combat | S | frigate |
| `vanguard` | Vanguard Gunship | combat | M | corvette |
| `bastion` | Bastion Line Cruiser | combat | L | destroyer |
| `dreadnought` | Dreadnought Command | combat | XL | destroyer |
| `mule` | Mule Cargo Runner | hauling | S | freighter |
| `hauler` | Bastion Hauler | hauling | M | freighter |
| `freighter` | Freeholder Freighter | hauling | L | freighter |
| `leviathan` | Leviathan Bulk Carrier | hauling | XL | freighter |
| `prospector_scout` | Prospector Scout | mining | S | survey |
| `prospector` | Prospector Mk II | mining | M | survey |
| `excavator` | Excavator Industrial | mining | L | survey |
| `motherlode` | Motherlode Platform | mining | XL | survey |

Build the 16 hero hulls first. Reuse visual-family language but keep distinct silhouettes.

### Pirates and NPC traffic

- Pirate size kits: `pirate_s`, `pirate_m`, `pirate_l`, `pirate_xl`. Syndicate styling, asymmetric
  armor, exposed weapons, red/amber accents.
- Faction patrol/escort: `concord_sentinel`, `freeholder_militia`, `syndicate_corvette`.
- Civilian roles: `miner`, `trader`, `fabricator` (small/medium industrial hulls).
- Logistics hauler: `logistics_hauler` with visible cargo modules.

### Stations (6 archetypes + outpost)

| id | use | notes |
| --- | --- | --- |
| `transit` | hubs and commerce | ring or cross-dock, lit approach lanes |
| `bastion` | security/listening | armored, sensor masts, weapon hardpoints |
| `refinery` | mining stations | smelters, chimneys, ore silos, radiator wings |
| `research` | relay/survey | dishes, labs, clean panels |
| `habitat` | commons/outposts | pressurized rings, windows, greenhouses |
| `shipyard` | construction | gantries, cradles, open bays |
| `outpost` | player/frontier | modular, compact, upgrade stages 1-3 |
| `mining_platform` | asteroid platform | drill head, ore hopper, solar wings, anchor legs |

Stations need a clear docking axis, emissive approach lights, and visible scale cues.

### Asteroid families (6)

| family | ores | look |
| --- | --- | --- |
| iron-nickel | hematite, pentlandite, coal | grey rock, rust blooms, dark pits |
| copper/pyrite | chalcopyrite, copper | brown rock, orange veins, green oxidation |
| bauxite | bauxite | red-pink rock, pale plates |
| titanium/platinum | ilmenite, rutile, platinum, iridium, chromite, cobalt | dark rock, bright silver veins |
| crystalline ice/lithium | ice, methane_ice, lithium, quartz | pale blue rock, glowing crystals |
| exotic core | resonance_crystal, rare_earth | dark green rock, pulsing green seams |

Provide 3 shape variants per family plus one large-asteroid variant. Add emissive crystal
variants but keep the ore readable under a moving light.

### Anomalies and props

- `derelict_freighter`, `unstable_wreck`, `hulk_cluster`: broken ship wreckage.
- `planetary_research`: sealed archive module, solar panels, antenna.
- `ghost_beacon`: pylon, dish, blinking transmitter.
- `micro_jump`: fold-ring gate with emissive accretion ring.
- `xenolith`: crystal shard cluster.
- Props: cargo pod (material/credit variants), jump gate, nav buoy, claim beacon, asteroid
  drill, ore canister, debris chunks, station antenna, radiator panel.

### Environment and VFX textures

- Star surface/glow, planet base/accent materials, gas-giant banding, ring systems.
- Nebula skybox or large background cards; no tiling seams on the play plane.
- Engine plume, RCS puffs, weapon muzzle flash, projectile/beam, shield impact, hull impact,
  explosion, smoke, sparks, dust, mining beam, jump flash.
- Deliver textures plus any meshes needed for trails/beams; VFX may be shader-driven later.

## 5. Audio specification

### Direction

Grounded industrial space: low reactor drones, hydraulic clunks, metal groans, electrical
arcing, filtered radio voices, distant station machinery. Music is restrained analog/drone
sci-fi with pulses and sparse tonal motifs; it must not overpower SFX. No orchestral bombast,
no trailer hits, no EDM drops, no recognizable melodies or artist imitation.

### Technical formats

- Source: 48 kHz, 24-bit WAV.
- Music: WAV stems plus a looped master; 44.1/48 kHz acceptable, no MP3.
- True peak max -1 dBTP. Music premaster around -18 LUFS integrated; SFX peak around -6 dBFS
  before engine mixing.
- Seamless sample-accurate loops. No DC offset, no clicks, no leading/trailing silence.
- Mono for point sources, stereo for music/ambience/UI beds where appropriate.
- Deliver FMOD-ready event names and parameter ranges; do not require proprietary plugins.

### Sound catalog

| Category | Required events |
| --- | --- |
| Music | `music/explore`, `music/travel`, `music/tension`, `music/combat`, `music/dock`, `music/menu`; layered stems for intensity 0-1 |
| Ambience | space bed, belt wind/dust, station interior, refinery floor, dock, warp/rift, alarm bed |
| UI | click, back, tab, confirm, error, slider, map ping, contract accept/complete, chat |
| Engines | small/medium/large engine loops, thrust layer, RCS puffs, reverse, spool-down |
| Weapons | gun, missile launch, missile flight, plasma, drone, rail/beam, muzzle, reload |
| Impacts | shield hit, hull hit, metal impact, ricochet, debris, explosion small/medium/large |
| Mining | beam loop, rock cut, fracture, collapse, ore collect, cargo pod pickup |
| Station | docking clamp, pressurize, door, elevator, factory hum, shipyard gantry |
| Alerts | combat alarm, hull critical, sensor disruption, missile lock, jump charge |
| Movement | jump charge, jump transit, micro-jump, autopilot engage, docking request |

FMOD events should expose useful parameters: `CombatIntensity` (0-1), `Speed` (0-1),
`Danger` (0-1), `DockState` (outside/approach/docked), and `SystemTone` where relevant.

## 6. Faction and material kits

Keep material libraries small and reusable:

- `concord_clean`: off-white paint, cyan emissive, blue glass, low roughness variation.
- `freeholder_worn`: rust/ochre paint, green accents, exposed pipes, higher roughness.
- `syndicate_dark`: charcoal, crimson/amber emissive, brass, angular armor.
- `industrial`: yellow/black hazard, bare steel, rubber, grease.
- `rock_*`: six asteroid families with shared detail maps and unique color masks.
- `wreck`: scorched, broken, no faction cleanliness; emissive hazards only.

## 7. Delivery layout and manifest

Use lowercase ASCII ids with underscores. No spaces or version suffixes in ids.

```text
assets/art3d/ships/<ship_id>/<ship_id>.glb
assets/art3d/ships/<ship_id>/<ship_id>_col.glb
assets/art3d/ships/<ship_id>/textures/...
assets/art3d/stations/<archetype>/<archetype>.glb
assets/art3d/asteroids/<family>/<family>_<variant>.glb
assets/art3d/anomalies/<anomaly_id>/<anomaly_id>.glb
assets/art3d/props/<prop_id>/<prop_id>.glb
audio/fmod/source/<event_id>.wav
audio/fmod/Orebound/                 (FMOD Studio project)
assets/audio/fmod/banks/Desktop/*.bank
audio/fmod/manifest.json             (optional production delivery manifest)
```

Every delivery includes `manifest.json`:

```json
{
  "asset_id": "kestrel",
  "kind": "ship",
  "name": "Kestrel-7 Surveyor",
  "files": {
    "lod0": "ships/kestrel/kestrel.glb",
    "lod1": "ships/kestrel/kestrel_lod1.glb",
    "lod2": "ships/kestrel/kestrel_lod2.glb",
    "collision": "ships/kestrel/kestrel_col.glb"
  },
  "bounds_m": { "length": 6.4, "width": 4.8, "height": 1.3 },
  "materials": ["concord_clean", "engine_cyan"],
  "textures": ["basecolor", "normal", "orm", "emissive"],
  "generator": "tool/model/version",
  "license": "original, commissioned for Orebound",
  "notes": "facing +X, origin center, applied transforms"
}
```

Also provide `asset_report.md` covering triangle/LOD counts, texture sizes, import warnings,
loop points, loudness measurements and any deviations.

## 8. Acceptance checks

- Godot 4.8 Forward+ imports every `.glb` with no errors.
- Models face +X, are Y-up, transforms applied, origin at the stated pivot.
- Textures are complete, power-of-two, correctly color-managed and PBR-valid.
- No missing materials, no magenta/black fallback surfaces, no inverted normals.
- LODs reduce triangle count monotonically and preserve silhouette.
- Collision proxy is simple and does not replace render geometry.
- Audio has no clipping, DC offset, clicks or leading/trailing silence; loops are seamless.
- Music sits under SFX in a test mix and exposes the requested parameters.
- All assets are original and contain no logos, text, trademarks or franchise references.
- Manifest and asset report match the files exactly.

## 9. Production priority

### Slice 1 - playable 3D vertical slice

1. `kestrel` player ship, `pirate_s`, `pirate_m`.
2. `transit` station (Vesta style), `refinery` station, `outpost`, `mining_platform`.
3. Iron-nickel, crystalline ice and exotic asteroid families, two variants each.
4. Cargo pod, jump gate, nav buoy, claim beacon, debris chunks.
5. Star, planet, ring and nebula environment assets.
6. Engine/RCS, gun, missile, impact, explosion, mining and jump VFX.
7. Engine loop, gun/missile/impact/explosion, mining loop, UI set, space/station ambience,
   explore/combat/dock music layers.

### Slice 2 - faction and traffic set

Remaining player hulls, faction patrol/escort, civilian miner/trader/fabricator, logistics,
pirates L/XL, station archetypes, remaining asteroid families, wreckage/anomalies.

### Slice 3 - polish and breadth

Remaining props, damage variants, rare/hero detail passes, UI icon set, music state expansion,
additional ambience and alert layers.

## 10. Prohibited and avoid

- No Star Wars, Star Trek, The Expanse, Firefly, Elite Dangerous, Star Citizen, EVE Online or
  any other franchise silhouettes, markings or sound-alikes.
- No text, logos, faction glyphs or UI baked into textures.
- No baked lighting, screen-space effects painted into textures, or fake bloom.
- No thin wire/antenna forests that alias at gameplay distance.
- No unified "greeble noise" covering readable shapes.
- No 4K textures on background props, no uncompressed audio, no MP3/ AAC sources.
- No generated asset that cannot be licensed for commercial use.
