# Ship model packs

## Individual NPC and faction ships (stage 4)

The per-ship GLBs in this folder are from the supplied stage 4 catalog
delivery (original procedural models; generator sources under
`tools/art/orebound_stage3/generator/`):

- `pirate_s.glb`, `pirate_m.glb`, `pirate_l.glb`, `pirate_xl.glb`
- `concord_patrol.glb`, `concord_escort.glb`
- `freeholder_patrol.glb`, `freeholder_escort.glb`
- `syndicate_patrol.glb`, `syndicate_escort.glb`
- `civilian_miner.glb`, `civilian_trader.glb`, `civilian_fabricator.glb`
- `logistics_hauler.glb`

Each ship has three LOD nodes whose visibility ranges are applied by
`ShipModelLibrary`, embedded 1K PBR textures, `+X` forward orientation and an
origin at the bounding-box centre. Convex collision bodies (`*_convcolonly`)
are stripped at load because they are presentation models.

`ShipModelLibrary` uses these files for pirate hostiles by size class, faction
patrols/escorts, civilian NPC roles, logistics traffic and corporation mining
pilots. The colliding/visual flight world still comes from the 2D simulation.

## Legacy merged AI packs (fallback)

`ship_pack.glb` is the processed Tripo3D 17-ship lineup split into
`pack_ship_01` … `pack_ship_17` with one shared atlas, and `faction_pack.glb`
is the processed 19-ship faction/pirate lineup (`faction_ship_01` …
`faction_ship_19`). They remain in the repository as fallbacks when an
individual ship GLB is unavailable. `ShipModelLibrary.player_model()` loads
the individual stage 2 hulls from `assets/art3d/hulls/` first and only falls
back to the legacy pack for an unknown hull id.
