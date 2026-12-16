# Stage 4 texture polish and planet generation

Original procedural generator scripts for the texture polish pass:

- `generate_planets.py` builds the equirectangular albedo/normal/roughness maps
  and the pre-lit 2D disc sprites in `assets/art3d/planets/` from every planet
  in `data/systems.json`.
- `enhance_textures.py` runs a deterministic detail/wear/PBR pass over the
  extracted model texture sets beside every individual GLB in
  `assets/art3d/{asteroids,hulls,ships,stations,structures,props,debris,anomalies}`,
  overwrites the extracted PNGs and re-embeds the new PNG bytes into each GLB
  so a clean checkout imports the same images. Rock sets get stronger mineral
  mottling, crack/vein networks, normal detail and crystalline/exotic emissive
  veins; tech sets get stronger local contrast, richer paint, edge wear,
  crevice darkening, scratches, varied roughness/metalness and a soft emissive
  bloom halo. Basecolour maps are stored as compact 192-colour adaptive-palette
  PNGs.

Requires Python 3 with numpy, scipy and Pillow. The scripts are deterministic
and safe to re-run over the committed catalog.

`generate_portraits.py` renders the twelve original `assets/portraits/pilot_01..12.png`
head-and-shoulders pilot portraits (mixed skin tones, genders, ages, hair, facial hair,
glasses, freckles, scars and uniform accents) using procedural PIL/numpy shading only,
with no external images.
