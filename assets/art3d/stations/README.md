# Procedural stations (stage 4)

Six individual station models from the supplied catalog delivery (original
procedural art; generator sources under
`tools/art/orebound_stage3/generator/`):

- `station_transit.glb` — spine, habitat ring and docking arms (`transit`,
  `commerce`, `hub` fallback)
- `station_refinery.glb` — tanks, furnace and stacks (`refinery`, `mining`)
- `station_habitat.glb` — rotating habitat ring (`habitat`)
- `station_research.glb` — lab sphere, dishes and ring (`research`)
- `station_bastion.glb` — armoured military station (`bastion`)
- `station_shipyard.glb` — gantry shipyard with hull in cradle (`shipyard`)

Each has 3 LOD nodes (40-52k triangles on LOD0), 2K embedded PBR textures,
axisymmetric `+X` docking axis and convex collision hulls. Collision bodies
are stripped at load for presentation; gameplay docking radii stay
simulation-authoritative. `PropModelLibrary.station()` maps station visual
keys and tiers onto these files and falls back to the legacy environment pack
only if a file is missing.
