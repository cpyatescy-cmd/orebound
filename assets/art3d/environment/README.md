# AI environment model pack

Source: `569150c7-8cba-4c45-a7b6-ca5cc0d271a2_0.glb` supplied for Orebound
(generated with Tripo3D). The original file is a single merged scene of station
structures, asteroids, haulers, a beacon/anomaly and buoys.

The committed `env_pack.glb` is a processed derivative:

- split into 16 named nodes (`env_prop_01` … `env_prop_16`);
- each cluster centered and its dominant axis rotated to **+X**;
- simplified to 25% of source triangles;
- one shared embedded texture;
- about 11.6 MB, suitable for the desktop 3D flight view.

`env_pack_manifest.json` records source triangle counts, part counts and bounds.

`PropModelLibrary` maps the nodes to:

| Nodes | Use |
| --- | --- |
| `env_prop_12`, `env_prop_06`, `env_prop_05`, `env_prop_10`, `env_prop_01` | station archetypes (transit/commerce/refinery/mining/research/habitat/bastion/shipyard/outpost) |
| `env_prop_02`, `env_prop_09`, `env_prop_11`, `env_prop_13`, `env_prop_14`, `env_prop_15`, `env_prop_16` | asteroid families |
| `env_prop_03`, `env_prop_04`, `env_prop_07` | logistics haulers |
| `env_prop_01` | anomaly core |
| `env_prop_08` | beacon buoy |

The assignments are placeholder mappings based on cluster size and appearance,
not final production identities. Replace nodes or the mapping when better art is
available.
