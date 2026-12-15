# Procedural props

`nav_buoy.glb` is the navigation buoy from the stage 2 `orebound_stage2_hulls`
delivery. It is an original procedural model (1,228 triangles, 1K
basecolor/normal/ORM/emissive textures embedded in the GLB, convex collision
hull named `*-convcolonly`).

`PropModelLibrary.buoy()` uses this model for signal beacons and falls back to
the environment pack if it is missing. The collision body is stripped at load
because the prop is presentation-only.

Generator sources, report, manifest and previews are kept under
`tools/art/orebound_stage2/`.
