# Procedural player hull models (stage 2)

Source: the `orebound_stage2_hulls` delivery supplied for Orebound, generated
procedurally by the original Python pipeline kept under
`tools/art/orebound_stage2/generator/` (numpy/scipy/Pillow), with no text,
logos or third-party designs.

The 16 committed GLBs (one per player hull) are:

| Hull | Class | LOD0 / LOD1 / LOD2 tris |
| --- | --- | --- |
| `kestrel` | S | 9,796 / 5,444 / 2,160 |
| `wraith` | S | 11,172 / 5,240 / 1,968 |
| `mule` | S | 11,212 / 5,560 / 1,692 |
| `prospector_scout` | S | 11,120 / 5,262 / 1,980 |
| `wayfarer` | M | 16,314 / 7,706 / 2,888 |
| `vanguard` | M | 16,292 / 7,654 / 2,852 |
| `hauler` | M | 16,356 / 7,788 / 3,020 |
| `prospector` | M | 16,328 / 7,718 / 2,524 |
| `odyssey` | L | 26,596 / 12,474 / 4,692 |
| `bastion` | L | 26,502 / 12,500 / 4,752 |
| `freighter` | L | 26,362 / 12,372 / 4,782 |
| `excavator` | L | 26,482 / 12,272 / 4,758 |
| `sovereign` | XL | 39,854 / 18,650 / 6,004 |
| `dreadnought` | XL | 39,796 / 18,570 / 7,016 |
| `leviathan` | XL | 39,708 / 18,618 / 5,946 |
| `motherlode` | XL | 39,614 / 18,530 / 5,594 |

Each GLB carries +X forward, +Y up, origin at the bounding-box centre, a 2K
PBR texture set (basecolor, normal, ORM, emissive) and convex collision bodies
named `*-convcolonly`. Godot's import extracts the embedded textures beside
each GLB, so the generated PNGs and `.import` files are committed as well.

`ShipModelLibrary` loads the model matching the ship id directly from this
folder, applies the per-node LOD visibility ranges from the GLB `extras` (the
untested `tools/art/orebound_stage2/lod_setup.gd` script is kept for reference
only and is not used as an import script), drops the convex collision bodies
because this is a presentation model, applies anisotropic texture filtering and
normalises each instance to the gameplay size class.

The original report, manifest, previews and generator sources live under
`tools/art/orebound_stage2/`.
