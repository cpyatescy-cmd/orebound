# Procedural debris (stage 4)

Five small scrap models from the supplied catalog delivery (original
procedural art): `debris_chunk.glb`, `debris_panel.glb`, `debris_plate.glb`,
`debris_strut.glb` and `debris_tank.glb` (about 1.1k triangles and 512 px
textures each).

`Main._spawn_debris()` places deterministic non-colliding scrap clusters in
wreck-type anomalies and belt edges. The 2D fallback draws matching scrap
polygons and `Flight3DView` mirrors each piece with the chosen GLB.
