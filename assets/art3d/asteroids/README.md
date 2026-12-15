# Procedural ferrous asteroid models

`ferrous_a.glb`, `ferrous_b.glb` and `ferrous_c.glb` are the three variants of
the `ferrous` asteroid family from the stage 2 `orebound_stage2_hulls`
delivery. They are original procedural models (4,800 triangles each, 1K
basecolor/normal/ORM/emissive textures embedded in each GLB, convex collision
hull named `*-convcolonly`).

`PropModelLibrary.asteroid()` selects one of the variants deterministically for
the iron-family ores (`hematite`, `iron`, `chromite`) and falls back to the
existing environment pack for the other ore families. Collision bodies are
stripped at load because the asteroid models are presentation-only.

Generator sources, report, manifest and previews are kept under
`tools/art/orebound_stage2/`.
