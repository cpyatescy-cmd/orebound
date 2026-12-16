# Procedural props

Models from the supplied stage 4 catalog delivery (original procedural art,
generator sources under `tools/art/orebound_stage3/generator/`):

- `nav_buoy.glb` — navigation/signal buoy, 1,228 triangles, 1K embedded PBR
  textures, convex collision hull stripped at load.
- `cargo_pod_s.glb`, `cargo_pod_l.glb`, `cargo_pod_sealed.glb` — jettisoned
  cargo pods for small stacks, large stacks/credit drops and volatile or
  contraband hazard-sealed pods.
- `claim_beacon.glb` — deployable claim marker shown in the 3D flight view.

`PropModelLibrary` exposes `buoy()`, `cargo_pod(kind)` and `claim_beacon()`;
the legacy environment pack is retained as a fallback for missing props.
