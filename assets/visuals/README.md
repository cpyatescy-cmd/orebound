# Presentation assets (optional)

Orebound ships no gameplay textures. These folders are the seam for
pre-rendered art: drop a set in and the view switches from procedural vector art
to a normal-mapped sprite. Delete it and the procedural fallback returns. The
`VISUALS` low tier always uses the procedural path.

## Layout

```
assets/visuals/
  ships/<ship_id>/          e.g. ships/kestrel
  stations/<tier>/          hub, commerce, mining, outpost
  asteroids/<ore_id>/       e.g. asteroids/hematite (falls back to asteroids/rock)
```

Each set may contain:

| File | Required | Purpose |
| --- | --- | --- |
| `albedo.png` | yes | Base colour, RGBA, transparent background |
| `normal.png` | optional | Godot normal map (X+, Y+, Z+) for `Light2D` |
| `specular.png` | optional | Grayscale/coloured specular mask |

A set is only used when `albedo.png` exists. Everything is loaded at runtime, so
no manifest or code change is needed.

## Authoring conventions

- Top-down view, **+X is forward**, artwork centred on the origin.
- **8 pixels per world unit.** A 480 px ship is 60 world units long.
- Asteroid art is authored for a **32-unit radius**; the view scales it to each
  rock's actual radius and the rock's mining shrink.
- Use linear filtering with mipmaps; keep alpha edges clean so the sprite reads
  well over the nebula.
- Station art should include its own superstructure. The docking envelope and
  status lights stay procedural on purpose.
- Gameplay overlays (ore patches, shield ring, weapon flash) remain procedural so
  they stay readable over any art.
