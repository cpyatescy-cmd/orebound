# Orebound art and sound: technical report (stage 1 slice + stage 2 hulls)

Generated procedurally by the pipeline in `scripts/generator/` (Python, numpy, scipy, Pillow). Everything is original, with no text, logos or third-party designs.

## What is in this delivery
| Asset | Type | Tris | Textures | File |
|---|---|---|---|---|
| `kestrel` (Concord livery) | S player hull, 3 LODs + 5 collision hulls | LOD0 9,796 / LOD1 5,444 / LOD2 2,160 | 2K (basecolor, normal, ORM, emissive) | `models/hulls/kestrel.glb` |
| `ferrous_a/b/c` | asteroid family, 3 variants | 4,800 each | 1K | `models/asteroids/` |
| `nav_buoy` | prop | 1,228 | 1K | `models/props/nav_buoy.glb` |
| 12 audio assets | 4 loops (incl. 2 engine stems, stereo ambience), 8 one-shots | n/a | n/a | `audio/` (WAV + OGG) |

Also included: Freeholder and Syndicate palette-test textures for the Kestrel (same UVs, so they drop straight onto the material), software-rendered QA previews in `previews/`, and `manifest.json`.

## Spec compliance (measured)
- **glTF validity:** Khronos glTF-Validator reports 0 errors on all 5 files. The only warning is the importer will generate tangents, which is expected.
- **Triangle budgets:** the Kestrel (S: 8k-14k), asteroids (2k-6k) and buoy (<2k) are all in range.
- **Manifold:** every LOD and asset has 0 open edges and 0 non-manifold edges after position welding, and 0 degenerate triangles.
- **UVs:** every island sits in its own packed rectangle, with 0 overlapping pairs and all UVs inside [0,1]. Gutter is 4 px.
- **Units and axes:** 1 unit = 1 m, +X forward, +Y up, +Z right, origin at bounding-box centre, transforms applied. Kestrel is 24.1 m long, 5.9 m tall, 16.2 m span.
- **Textures:** Kestrel 2K at about 63 px/m. Asteroids and buoy 1K. The glb files embed the textures.
- **No baked lighting:** base colour is albedo only. Cavity occlusion is in the ORM red channel, and no painted shadows or highlights are used.
- **Audio:** 48 kHz, 16-bit WAV plus libvorbis q5 OGG. Loops measure -16.0 LUFS integrated, and gated one-shots measure about -18 to -24 LUFS because transient-heavy sounds hit the -1 dBTP ceiling first. Sounds under 0.5 s are peak-normalised to -3 dBFS. All true peaks are at or below -1 dBTP. Loops are seamless by construction (integer cycles and periodic FFT-shaped noise).

## Godot 4.8 import notes
- **Not yet verified in the editor.** I had no Godot available. The files are valid glTF, but the import behaviours below are untested.
- **Orientation:** the files keep +X forward as specified. Godot's convention is -Z forward, so a ship node needs a -90 degree Y rotation if you want `-basis.z` to be its nose.
- **Collision:** meshes named `*-convcolonly` should import as convex collision shapes.
- **LODs:** the three LODs are sibling nodes `kestrel_LOD0/1/2` with `visibility_range_*` stored in node extras. `scripts/lod_setup.gd` applies them. Ranges are my assumption (0-120 / 120-400 / 400-1200 m), so tune them to your camera.
- **Materials:** each file has one material, using a shared ORM for occlusion and metallic-roughness.

## Known limitations (read before judging the art)
- **This is parametric art, not sculpted.** Hulls are lofted superellipse sections plus box greebles. They read well in silhouette and hold the Concord, Freeholder and Syndicate palettes, but they will not match hand-modelled hero work. Treat them as production placeholders with correct budgets and conventions.
- **QA by software preview only.** I checked renders from a simple flat-shaded software rasteriser, not a PBR engine, so wear, roughness and normal-map strength still need a look under your star light.
- **Wear is texture-space.** Edge wear and panel lines are generated per UV island, so wear sits on island borders and marked corner lines, not on true geometric edges. Lofts are smooth-shaded, so flat-panel hard edges only exist on box greebles.
- **Asteroid texel density is low:** 8.5 / 5.3 / 3.9 px/m on a 1K map. Plan on in-engine detail or triplanar texturing for close mining, or I can move L asteroids to 2K.
- **Collision is convex only.** Asteroids and the buoy use one hull each, and the Kestrel uses five. There is no concave mining-surface proxy.
- **Palette tests are livery only.** The Freeholder and Syndicate Kestrels reuse the Concord shape. They test colour, wear and patches, not faction silhouettes (Syndicate should be angular).
- **Audio is synthesised.** It is functional placeholder-quality (filtered noise, FM, additive), not recorded or designed to a final mix.
- **Assumptions:** loudness targets, LOD ranges, 1K asteroid textures and LOD triangle ratios (about 55% / 22%) were my choices.

## Proposed names (please rename freely)
- **Asteroid families (6):** `ferrous` (built), `silicate`, `carbonaceous`, `icy`, `crystalline`, `exotic`.
- **Anomaly types (7):** `derelict_wreck`, `ion_storm`, `gravity_well`, `dust_nebula`, `signal_source`, `crystal_bloom`, `spatial_rift`.

## Remaining catalog (stages 2 to 4)
15 other player hulls, pirate S/M/L/XL kits, patrols and escorts, civilian ships, logistics hauler, 6 stations, outpost, mining platform, jump gate, 5 other asteroid families (x3 variants), 7 anomalies, cargo pods, claim beacon, debris, VFX textures, and the rest of the audio set. To scale the Kestrel pipeline to these I need your size class (S/M/L/XL) and a one-line role for each hull.


---
# Stage 2 addendum: the other 15 player hulls

All 16 player hulls now exist. Every hull has 3 LODs, a 2K texture set embedded in its `.glb`, convex collision hulls (`*-convcolonly`) and sits in the manifest. Lengths follow your ShipModelLibrary ratios (S 3.2 : M 4.8 : L 7.0 : XL 10.0), mapped onto the Kestrel at 24 m: **S 24 m, M 36 m, L 52.5 m, XL 75 m** (my mapping, so change `LEN` in `run_hulls.py` if your world scale differs).

| Hull | Class | LOD0 / LOD1 / LOD2 tris | Texel px/m | Collision hulls |
|---|---|---|---|---|
| `wayfarer` | M | 16,314 / 7,706 / 2,888 | 40.0 | 6 |
| `odyssey` | L | 26,596 / 12,474 / 4,692 | 32.5 | 8 |
| `sovereign` | XL | 39,854 / 18,650 / 6,004 | 15.9 | 7 |
| `wraith` | S | 11,172 / 5,240 / 1,968 | 71.2 | 7 |
| `vanguard` | M | 16,292 / 7,654 / 2,852 | 43.5 | 5 |
| `bastion` | L | 26,502 / 12,500 / 4,752 | 24.0 | 6 |
| `dreadnought` | XL | 39,796 / 18,570 / 7,016 | 17.7 | 7 |
| `mule` | S | 11,212 / 5,560 / 1,692 | 60.9 | 4 |
| `hauler` | M | 16,356 / 7,788 / 3,020 | 27.2 | 5 |
| `freighter` | L | 26,362 / 12,372 / 4,782 | 21.0 | 13 |
| `leviathan` | XL | 39,708 / 18,618 / 5,946 | 13.3 | 11 |
| `prospector_scout` | S | 11,120 / 5,262 / 1,980 | 76.2 | 5 |
| `prospector` | M | 16,328 / 7,718 / 2,524 | 46.1 | 6 |
| `excavator` | L | 26,482 / 12,272 / 4,758 | 26.2 | 10 |
| `motherlode` | XL | 39,614 / 18,530 / 5,594 | 19.2 | 7 |

**Measured:** all 15 LOD0 counts are inside their class budget (S 8-14k, M 12-20k, L 20-32k, XL 30-48k). Every LOD of every hull has 0 open and 0 non-manifold edges and 0 UV overlaps, and all 15 files pass the Khronos validator with 0 errors (the only warning is the importer-generated tangents note).

**Silhouette language:** Wraith is a needle interceptor, Vanguard a twin-boom gunship, Hauler a spine with a container block grid, Freighter a truss with three cargo bays and fuel tanks, Leviathan three giant tanks on a spine, and the miners carry ridged drill heads (Scout one, Prospector one large, Excavator three, Motherlode a spinal boom plus arm drills). Sovereign, Bastion and Dreadnought are the weakest differentiated trio: all are broad armoured wedges, told apart mainly by the Dreadnought's spinal barrel, the Bastion's broadside turret rows and the Sovereign's mining arms.

**Limits specific to this stage:**
- **Texel density falls with size:** 2K spread over a 75 m hull gives 13-19 px/m on XL ships (Kestrel 63). They will look soft at close range. Options: a second texture set for XL, or trim-sheet and detail-normal tiling in Godot.
- **Large box surfaces are flat:** containers, bays and bridge blocks are single panels with wear at their borders, so big faces read plain next to the lofted hulls.
- **LOD2 triangle ratio varies:** LOD2 is 12-25% of LOD0, and greebles (turrets, vents, plates) drop out at LOD1/LOD2 by design.
- **Livery is my assumption** (see manifest `notes`); repainting a hull in another faction palette is a one-line change in `run_hulls.py` and takes seconds.
- **Not yet checked in a real engine,** same as stage 1.


---
# Final addendum: everything else in the catalog

All catalog items from the brief now exist. In total: **74 model files** (45 with 3 LODs), **14 VFX textures** and **80 audio assets** (WAV + OGG each). Every `.glb` passes the Khronos validator with 0 errors (the only notes are the expected generated-tangents message). Across all models: 0 LOD0 budget failures, 0 open or non-manifold edges, 0 overlapping UV islands.

| Group | Models | LOD0 tris | Texture size(s) |
|---|---|---|---|
| Player hulls (16) | 16 | 9,796-39,854 | 2048 |
| NPC ships: pirate S/M/L/XL, patrol/escort x3 factions, 3 civilians, logistics hauler (14) | 14 | 11,210-39,740 | 1024 |
| Stations (6) | 6 | 51,804-51,982 | 2048 |
| Outpost | 1 | 20,400-20,400 | 2048 |
| Mining platform | 1 | 26,444-26,444 | 2048 |
| Jump gate | 1 | 32,922-32,922 | 2048 |
| Asteroids: 6 families x 3 variants (18) | 18 | 4,800-4,800 | 1024 |
| Cargo pods (3) | 3 | 1,174-1,208 | 1024 |
| Nav buoy | 1 | 1,228-1,228 | 1024 |
| Claim beacon | 1 | 1,182-1,182 | 1024 |
| Debris (5) | 5 | 1,128-1,180 | 512 |
| Anomalies (7) | 7 | 20-14,504 | 1024, 2048 |

**What was added in this stage**
- **Pirates (S/M/L/XL):** one hull per size in a scrap-and-red pirate palette. I read "kits" as one complete ship per size, so say so if you wanted modular parts.
- **Patrols and escorts:** a Concord, Freeholder and Syndicate patrol (S) and escort (M), told apart by hull exponent and wing shape (rounded delta, boxy blunt, angular swept). Glow light bars mark patrol craft.
- **Civilians and logistics:** miner (S, Freeholder), trader and fabricator (M, neutral), logistics hauler (M, neutral).
- **Stations:** transit (spine, ring, 8 docking arms), bastion (armoured, turret towers), refinery (tanks, furnace, stacks), research (sphere lab, dishes, ring), habitat (rotating ring), shipyard (gantry cradle with a hull under construction). All are axisymmetric about the +X docking axis, with the origin on that axis.
- **Outpost, mining platform, jump gate:** the brief gave no triangle budgets for these, so I chose 15-25k, 20-32k and 25-40k. Ring colliders on the gate (and station rings) are 8 sector hulls per ring so a ship can fly through.
- **Asteroids:** the remaining five families (silicate, carbonaceous, icy, crystalline, exotic), 3 variants each, 4,800 tris, 1K. Crystalline and exotic carry emissive glints and veins.
- **Props and debris:** 3 cargo pods, claim beacon, nav buoy (props under 2k tris, 1K) and 5 debris pieces (512 textures).
- **Anomalies (all seven):** derelict wreck, gravity well, ion storm, signal source, crystal bloom and spatial rift are 3-LOD models. The dust nebula is 10 alpha-blended cards using `vfx_nebula_dust_atlas.png`. Only the derelict, and simple bodies on the others, have collision; most anomalies are meant to be non-solid.
- **VFX textures (14):** engine plume, soft glow, beam core, spark burst, 16-frame explosion flipbook, smoke, dust, shield ripple, scan ring, lens star, jump swirl, nebula atlas, ion arc atlas. Straight-alpha PNGs, with suggested blend modes in the manifest.
- **Audio (80 total):** 18 loops (engine idle/thrust stems for S/M/L/XL, machinery, alarms, scanner, shield, beacon), 13 stereo ambient beds (6 stations, 7 anomalies), 3 music stems (120 BPM, same 16 s length so they layer), and 46 one-shots (weapons, explosions, mining hits, docking, jump, UI, alerts). Beds are mastered to -20 LUFS, music to -18, loops to -16 or -18, and one-shots to -18 (peak -3 dBFS when under 0.5 s). Every true peak is at or below -1 dBTP and every loop seam is clean.

**Honest limits**
- **Texture density is low on big structures.** 2K over a 380-700 m station gives 1.4-3.7 px/m (structures 2.5-10), and 1K on large NPC ships gives about 6-43 px/m. To keep the maps readable I enlarged the panel and wear pattern automatically for these, so plating reads as large slabs rather than real-scale panels. For close-up quality plan on tiling detail normals or trim sheets in Godot.
- **Placeholder-grade art.** Everything is parametric geometry with generated textures and synthesised audio. Silhouettes are role-legible, but it is not hand-modelled or recorded work.
- **Previews are from a basic software renderer,** so emissive, wear and normal-map detail are not shown. The jump gate disc, rings and anomalies look dark in the previews because they rely on emissive.
- **Not tested in Godot 4.8.** Check `*-convcolonly` collision import, the `lod_setup.gd` LOD script, the -Z-forward rotation, and the alpha-card material on the dust nebula.
- **My assumptions to confirm:** station factions/liveries (bastion and research Concord, refinery and outpost and platform Freeholder, transit, habitat, shipyard and gate neutral), real-world scale of structures (stations 380-700 m, gate 300 m, outpost 90 m, platform 220 m), anomaly sizes (80-600 m), loudness targets, and the proposed asteroid-family and anomaly names.
