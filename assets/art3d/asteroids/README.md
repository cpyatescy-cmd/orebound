# Procedural asteroid models (six families)

The 18 committed asteroid GLBs are original procedural models from the
supplied catalog delivery (generator sources under
`tools/art/orebound_stage3/generator/`):

- 6 families × 3 variants: `ferrous`, `silicate`, `carbonaceous`, `icy`,
  `crystalline`, `exotic` (`*_a`, `*_b`, `*_c`).
- 4,800 triangles each, 1K basecolor/normal/ORM/emissive textures embedded in
  each GLB, one convex collision hull named `*_convcolonly`.
- Collision bodies are stripped at load because the asteroid models are
  presentation-only.

`PropModelLibrary.asteroid()` maps each ore id to a family and chooses one of
its three variants deterministically from the ore + seed text. The mining
voxel view samples the chosen model's base-colour texture for its rock/ore
palette through `PropModelLibrary.asteroid_palette()`.
