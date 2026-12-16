# Procedural anomalies (stage 4)

Seven anomaly models from the supplied catalog delivery (original procedural
art; generator sources under `tools/art/orebound_stage3/generator/`):

- `anomaly_derelict_wreck.glb` — broken hull drifting
- `anomaly_ion_storm.glb` — core with arcing bolts
- `anomaly_gravity_well.glb` — core with accretion rings
- `anomaly_dust_nebula.glb` — 10 alpha-blended dust cards
- `anomaly_signal_source.glb` — emitting pylon
- `anomaly_crystal_bloom.glb` — emissive crystal growth
- `anomaly_spatial_rift.glb` — torn space with shards

`PropModelLibrary.anomaly()` maps the existing gameplay anomaly ids
(`derelict_freighter`, `unstable_wreck`, `xenolith`, `ghost_beacon`,
`hulk_cluster`, `planetary_research`, `micro_jump`, `wreck_field`,
`abandoned_station`, `rich_ore_cache`) onto these models and scales them to
the scan-site radius.
