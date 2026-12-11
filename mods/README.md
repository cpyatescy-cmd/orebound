# Orebound data mods

Drop a folder into `user://mods` (normally `%APPDATA%\Godot\app_userdata\Orebound\mods`),
next to the executable in `mods/`, or under `res://mods` for bundled mods.

Each mod folder needs `mod.json`:

```json
{
  "id": "my_mod",
  "name": "My Mod",
  "version": "1.0.0",
  "author": "You",
  "description": "What it changes.",
  "enabled": true,
  "load_order": 100,
  "data_dir": "data"
}
```

Then add JSON files in `data/` using the same names as `data/*.json` in the base game:
`items.json`, `recipes.json`, `systems.json`, `skills.json`, `contracts.json`,
`factory_modules.json`, `market.json`, and so on.

Merge rules:

- dictionaries merge recursively, so a mod can override only the fields it needs;
- arrays with `"id"` entries merge by id and update existing entries;
- arrays without ids append;
- later `load_order` values load after earlier ones and win conflicts;
- `market.json` merges the `buy` array by item id and can override `fuel_price`.
- `server_only: true` in `mod.json` makes a mod load only on a dedicated server
  started with `--server`; normal single-player and hosted games ignore it.

The example folder is disabled by default. Set `"enabled": true` to try it.
Runtime server mods are `.mod.json` packages activated from the dedicated-server
dashboard **MODS** tab. They are not auto-loaded. Activation notifies connected
pilots and reconnects them with the updated content hash; new joiners receive the
runtime patch during handshake. A runtime mod can be deactivated from the same
tab, which restores the base content set and reconnects everyone again.

Runtime packages carry `id`, `name`, `version`, `description` and a `balance`
patch. Supported keys include `npc_ship_color`, `support_repair_enabled`,
`support_repair_radius`, `support_repair_amount`, `support_repair_interval`,
`support_repair_credits` and `allow_t0_construction`.

Bundled runtime packages:

- `test_green_npcs.mod.json` — all NPC ships render green.
- `support_repair.mod.json` — repairs nearby friendly/civilian NPC hulls and pays
  the pilot credits for the service.
- `t0_platforms.mod.json` — allows player factories, asteroid claims and mining
  platforms in tier-0 communal systems such as Sol.

At startup the merged content set is validated. Malformed IDs, duplicate array IDs, missing item,
skill, blueprint, system or faction references, and unknown effect values are printed as
`[CONTENT] WARNING` lines and exposed through `/api/content`. A canonical content hash is included
in multiplayer handshakes, so clients with different base+mod content are rejected before joining.

New mod content should use a stable prefix such as `mymod_item` or `mymod:item` to avoid collisions.
Overrides of base content are still resolved by load order; declare intentional overrides in the
mod manifest so future versions can warn on accidental collisions.

Mods are data-only at the moment: items, recipes, systems, ships, skills, contracts,
events, modules, blueprints, factions, haulers, officers, anomalies, contraband,
campaign steps, factory modules, salvage tables, locale strings and market data. Runtime scripts,
new scenes and arbitrary code are not loaded from mod folders for safety.
