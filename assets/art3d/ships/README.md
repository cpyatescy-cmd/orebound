# AI ship model pack

Source: `9d22e866-2ea3-4865-ad89-ba627dc60c02_0.glb` supplied for Orebound
(generated with Tripo3D). The original file is a single merged lineup of 17
ships stacked along Y, one 1.48M-triangle mesh and one JPEG texture.

The committed `ship_pack.glb` is a processed derivative:

- split into 17 named nodes (`pack_ship_01` … `pack_ship_17`) by connected
  geometry clusters;
- each cluster centered on its origin and rotated so forward is **+X**;
- simplified to 25% of source triangles (about 370k triangles total);
- one shared embedded 1.36 MB texture;
- compact 10.6 MB GLB, suitable for the desktop 3D flight view.

`pack_ship_manifest.json` records source triangle counts, part counts and
bounds per ship.

`ShipModelLibrary` maps player hulls and size classes to the pack nodes. The
current mapping is an art-placeholder assignment, not a final hull identity.
Replace individual nodes or the mapping when production models arrive.

## Faction / pirate pack

`faction_pack.glb` is the second supplied AI lineup
(`f01d3c1a-2c25-4176-ad53-d9d777e39b4c_0.glb`). It was processed the same
way: 19 named nodes (`faction_ship_01` … `faction_ship_19`), dominant axis
rotated to +X, centered, simplified to 25% and packed with a shared texture.
`faction_pack_manifest.json` records the split bounds. Combat ships use named
aliases from `ShipModelLibrary` for pirate S/M/L/XL and faction patrols/escorts.

