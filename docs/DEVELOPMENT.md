# Development guide

Project layout, save locations, the local data API, tests and data-driven extension points. Crash reporting lives in [REPORTING.md](REPORTING.md); issue automation and nightly builds live in [AUTOMATION.md](AUTOMATION.md).

## Project layout

```
project.godot              Godot project + autoloads + window settings
build_mobile.ps1           Android export helper (see docs/MOBILE.md)
.github/workflows/         CI, issue triage, autofix, feature list and nightly release
.github/ISSUE_TEMPLATE/    Bug and feature issue forms
scripts/ci/                Python automation and Godot install scripts for Actions
tools/report_relay/        Cloudflare Worker for anonymous client reports
docs/MOBILE.md             Android Studio/JDK 17 build guide
docs/REPORTING.md          Crash-report payload, queue and transport guide
docs/AUTOMATION.md         Public reporting, triage, autofix and nightly pipelines
scenes/main.tscn           Single root node; the world is built in code
scripts/
  autoloads/
    debug_log.gd           Crash detector, session heartbeat and persistent debug log
    report_service.gd      Crash/bug report builder, local queue and GitHub issue upload
    db.gd                  Loads JSON data and every lookup (items, recipes, modules,
                           blueprints, anomalies, campaign, contraband, locale)
    game.gd                Run state: cargo, credits, fuel, hull/shield, skills, ships,
                           loadouts, factory state, research, officers/escorts, haulers,
                           combat, anomalies, campaign, price history, heat, contracts,
                           limit orders, hull insurance, travel, galaxy/claims, factory
                           APIs and save/load
    loc.gd                 Localisation lookup with English fallback
    audio.gd               Procedural UI/combat tones and ambient score (skipped headless)
    server_log.gd          Dedicated-server INFO/NET/ADMIN file logger
    net.gd                 Host/client invite codes, eight-player RPC relay, sector chat,
                           leaderboard, dedicated server, admin console and snapshots
    market_api.gd          Local HTTP API for markets, factories, orders, chat and server data
  world/
    main.gd                Builds systems, flight loop, docking, outposts, faction ships,
                           pirates, escorts, anomalies and the selftest
    ship.gd                Flight, fuel, mining beam, weapons, shields, layered hull models
    asteroid.gd            Faceted lit rocks, ore tags, volatile bursts, shrink/fade
    large_asteroid.gd      Huge static ore bodies and deployed mining-platform visuals
    belt_ring.gd           Named asteroid-belt footprints drawn on the scaled world map
    remote_ship.gd         Lightweight remote-player proxy for online sessions
    npc_ship.gd            Faction miners, traders and fabricators with independent AI
    combat_ship.gd         Pirate raiders and player escorts with simple combat AI
    pirate_poi.gd          Player-specific pirate clearance site marker
    anomaly.gd             Pulsing derelict / anomaly salvage sites
    logistics_ship.gd      Visible hauler, ore-barge and export freighter traffic
    station.gd             Modular industrial hub / outpost models and docking radius
    starfield.gd           Parallax star layers
    cosmetics.gd           Star, planet and survey-beacon props
  ui/
    hud.gd                 Status, hull/shield/cargo/fuel, heat, platforms, events,
                           tracked build, objective/contract/campaign log, chat, notifications
    mining_view.gd         Rotating multi-patch asteroid view, mouse/touch laser, volatile pressure
    minimap.gd             Radar of rocks, large asteroids, stations, faction traffic
    station_ui.gd          Movable/resizable Refine / Fabricate / Market / Storage /
                           Skills / Research / Cargo / Shipyard / Outfitting / Upgrades /
                           Factory Floor / Fleet / Trade / Contracts / Star Map window
    station_vista.gd       Animated planet/ring-station backdrop behind the docked window
    factory_grid.gd        Interactive expandable factory grid, visible belt cargo, gamepad cursor
    factory_iso_view.gd    3D orthographic isometric factory view with procedural meshes
    star_map.gd            Clickable galaxy canvas with discovered/uncharted contacts
    touch_controls.gd      Android multi-touch stick and action buttons mapped to InputMap
    price_chart.gd         Trade-tab price-history line chart
  services/
    save_service.gd        Versioned save migration boundary
    galaxy_service.gd      Deterministic seed-based deep-space system generation
    fleet_service.gd       Officers, escorts, haulers, upkeep
    combat_service.gd      Player damage, shields, kill bounties, combat lock
    story_service.gd       First Light intro plus three long storylines, signal nodes, war fronts, station needs, codex
    exploration_service.gd Anomaly salvage and campaign
    contract_service.gd    Timed and bounty contracts
    outfitting_service.gd  Loadouts and blueprint research
    economy_service.gd     Prices, factions, events, trade, smuggling and shortages
    game_crash_logger.gd   Godot Logger bridge for engine errors and stack traces
    mod_loader.gd          Data-only mod discovery and JSON merge rules
data/
  items.json               78 items: ores, refined goods, refined components,
                           fabricated components, chemicals, commodities,
                           contraband and story artefacts
  recipes.json             46 tiered real-process refining and fabrication recipes
                           with build times and skill/research gates
  market.json              Base buy prices and fuel price
  balance.json             Global economy/progression/combat/mining multipliers
  hull_upgrades.json       30 S/M/L/XL-rated hull upgrade lines with effects, caps and gates
  hull_licenses.json       16 role/size hull licenses with costs and skill gates
  reporting.json           GitHub repository, optional relay endpoint and crash-report defaults
  npc_requests.json        8 trade/contract request templates for faction-ship hails
  objectives.json          Goal chain with credit/skill rewards
  systems.json             Eight hand-authored systems: five core plus the three
                           story-gated Silent Reach systems; deeper frontier is generated
  ships.json               16 hulls across general/combat/hauling/mining and S/M/L/XL sizes
  skills.json              24 skills across seven tiers, including deep-space jump charts
  contracts.json           19 base extraction / processing / delivery / bounty contracts
  salvage.json             Small / medium / large wreck salvage tables by hull size
  factions.json            Three trading powers, home systems, colors and NPC rosters
  events.json              12 system events with duration and price modifiers
  modules.json             13 ship modules for weapon / shield / engine / utility slots
  blueprints.json          10 research blueprints with prerequisites and unlocks
  haulers.json             2 player logistics freighters
  officers.json            10 hireable officers with permanent bonuses
  anomalies.json           5 derelict / anomaly types with loot tables
  campaign.json            8-step narrative goal chain
  storylines.json          Three story arcs with chapters, missions, choices and war fronts
  story_dialogue.json      Intro, chapter, objective, campaign, contract, docked and ending dialogue
  characters.json          Eight recurring speakers with roles, colours, bios and portraits
  codex.json               26 lore and ending entries unlocked by story progress
  enemies.json             7 data-driven hostile archetypes and special behaviours
  station_profiles.json    Per-system station prosperity, morale, charter and needs
  contraband.json          Illegal goods, multipliers and fines
  locale.json              English and Spanish UI strings
  factory_modules.json     21 placeable factory-floor modules (power, processors, ports,
                           storage, defenses, conveyors, splitters, mergers, repair crews,
                           station-wide upgrades, free delivery point)
assets/
  portraits/               8 original pilot portraits used by the COMMS panel
  scenes/                  8 context illustrations for intro and story transmissions
web/
  market.html              Live market API page (auto-refresh)
  factory.html             Factory / outpost / production / server API page (auto-refresh)
mods/
  README.md                Data-mod authoring and merge rules
  example_mod/             Disabled example mod (items and recipes)
docs/                      Preview screenshots, feature comparison and platform requirement notes
```

Everything is code-first (no `.tscn` trees to maintain), so the whole game is readable as
GDScript. The HUD and station UI are built procedurally.

### Where saves live

`%APPDATA%\Godot\app_userdata\Orebound\orebound_save.json`

The station **CLONE** button writes `orebound_clone_backup.json` beside it; **RESTORE** loads that local clone backup.

Saves include the expanded state: current system, discovered systems, owned/current ship,
skills, skill points, reputation, station storage, active/completed/failed contracts and their
deadlines/quick bonuses, the tracked recipe, per-system outposts, asteroid claims, the galaxy seed
and generated frontier data, depleted asteroid IDs,
timed build jobs, platform reserves/production, market pressure, faction reputation/wealth,
active system events, the economy feed, hull/shield, fitted modules and stored modules,
researched blueprints, officers/escorts, logistics haulers, scanned
anomalies, campaign progress, story chapter progress/flags/choices, signal-node scans, war
fronts, station prosperity/morale/needs/charters, unlocked codex entries, price history,
contraband heat, enforcement fines and each
system's factory grid, expansion size, per-building buffers, belt cargo, manual recipes, damage,
raid timer/wave, build progress and output totals.

`SaveService.VERSION` is **3**. Migrations fill missing fields for older saves, so a save
from an earlier alpha keeps loading. Unknown fields from a newer save are retained in
`Game._save_extras` and written back on the next save, so loading a newer save in an older
build does not discard data it does not understand.

---

## Local data API and web pages

With the game or dedicated server running, the local API is available at:

```text
http://127.0.0.1:8787/api/markets
http://127.0.0.1:8787/api/markets/sol
http://127.0.0.1:8787/api/factories
http://127.0.0.1:8787/api/factories/sol
http://127.0.0.1:8787/api/outposts
http://127.0.0.1:8787/api/production
http://127.0.0.1:8787/api/galaxy
http://127.0.0.1:8787/api/orders
http://127.0.0.1:8787/api/chat
http://127.0.0.1:8787/api/mods
http://127.0.0.1:8787/api/content
http://127.0.0.1:8787/api/server
http://127.0.0.1:8787/api/server/dashboard
http://127.0.0.1:8787/api/server/logs
http://127.0.0.1:8787/api/players
http://127.0.0.1:8787/api/health
```

Open `http://127.0.0.1:8787/` in a browser for links to the auto-refreshing pages, or open
`web/market.html`, `web/factory.html` and `web/server.html` directly. The market page shows
buy/sell prices, stock, pressure and event modifiers; the factory page shows factory status,
module health, per-item/per-recipe production rates, asteroid claims, platform reserves, and
connected-player/server data. The server page shows graphical versions of every read feed —
player credit bars, market price/spread/stock/pressure charts, factory power/health/module grids,
production rates, order-book depth, chat/leaderboard, galaxy tiers/PVP zones, mods and content
counts — plus server stats, a live debug-log tail and an admin console. It takes the `?token=`
value printed by the dedicated server. All pages refresh automatically and use CORS-friendly JSON.

Admin command requests are `POST /api/admin/command` with an `X-Admin-Token` header and a JSON
body such as `{"command":"status"}`. Runtime mod activation and deactivation use
`POST /api/admin/mod/activate` with `{"package": {...}}` and `POST /api/admin/mod/deactivate`
with `{"id": "..."}`. Admin console commands also include `spawn ship <kind> [tier]`,
`spawn station [tier] [name]`, `spawn pod <item|credits> <amount> [credits]` and
`give <item|credits> <amount>`. Append `peer <id>` to target a connected pilot; without it the
command uses the host's live world or the first connected client. The token is generated when a host or dedicated server
starts and is printed in the console as part of the `/server.html?token=...` URL. The API binds
to `127.0.0.1` only. A client joining a session stops its local API so the host remains the only
live server instance.

## Debug and crash logs

A `DebugLog` autoload runs for every game, dedicated server and self-test session:

- `user://logs/orebound_debug.log` records session start, clean exits, engine errors and
  stack traces from the custom Godot `Logger`.
- `user://logs/orebound_session.json` is refreshed every two seconds with scene, system,
  ship, credits, hull, fuel, cargo and contract state.
- If the previous session did not write a clean exit (window close, menu quit, admin quit,
  screenshot or self-test), the next launch appends a **PREVIOUS SESSION ENDED
  UNEXPECTEDLY** block with the last heartbeat state.
- Window-close requests are intercepted so normal closes are marked clean; a forced kill or
  engine crash leaves the heartbeat available for diagnosis.


## Tests

A headless self-test covers data loading, cargo capacity, the full smelt chain, skill unlocks,
timed build jobs and progress/total scaling, batch crafting from cargo and station storage,
recipe ordering/tracking, station tab persistence, ship purchase/stats, timed contract turn-ins
and quick bonuses, contract expiry, bounty contracts, system travel, volatile data and
distance-scaled burst damage, hull/shield
damage, large asteroids and platform production, traffic-scaled and live-accelerated asteroid recovery, player/NPC supply pressure, faction
reputation, system events, objectives, module fitting/refitting, factory upgrades, blueprint
research and prerequisites, officers/escorts/haulers, anomaly salvage, size-scaled bounty
salvage, seed-randomised spawns and
scanner-range minimap reveal, price history and trade
routes, black-market contraband and heat, the narrative campaign, physical factory placement,
per-building buffers, belt cargo movement, manual machine recipes, power shortage, factory
raids/damage/repairs, floor expansion, base defense, dismantle refunds, upkeep/unpaid wages,
blockade risk, shortage contracts, belt splitters, factory health/auto-repair, hauler
manifests, outpost tiers, exchange stock, scanner/autopilot fittings, UI settings and rebinding,
localisation, controller bindings, factory view construction and immediate normal-window
restoration when leaving it, seed-deterministic galaxy generation, star-proximity fuel
regeneration and emergency ion-drive limits, ten-second combat locking and blocked docking,
three data-driven storylines with signal nodes, war fronts, station needs, codex endings,
character-driven intro and comms sequences with pilot portraits and context scene art,
mission/objective/campaign/contract dialogue
callbacks, docked station transmissions,
core-system pirate pressure, deterministic
clearance POIs and dedicated raider packs,
deep-space ownership and claims, one-factory-per-system limits, factory production snapshots,
jump tech gates and locked-route explanations, persistent news-ticker text, star-map legend
filters and saved navigation pins, invite-code round-trips, eight-player network limits, the
headless admin console, server API snapshots, data-mod merge rules, content validation and
content-hash matching, dedicated-server file logging, limit-order escrow and fills, broker fees,
hull insurance and ship replacement, chat sanitisation and leaderboard sorting, extraction
contracts from cargo and station storage, industry recipe search filtering and keyboard-focus
guard, hull-plate recipe-chain verification, tiered refining-to-component and fabrication
chains with skill locks, campaign-gated skills and research, contract type sub-tabs,
cargo manifest/jettison/transfer checks, NPC trade/contract hail generation and acceptance,
debug log and crash-heartbeat checks, crash-report title/body generation, screenshot capture,
the local report queue and cleanup, the auto-crash toggle and the in-game bug reporter dialog,
per-station hull storage and storage-aware shipyard
listing, tiered hull-upgrade lines with skill/research locks, rotating station officer rosters
and hired-officer dismissal, full-page text/button fit auditing, contract danger ratings driven
by requirements and current loadout, market event effect/timer cards with extended event
durations, shipyard-category grouping for outfitting, window-aware station UI reflow with one
mission-log-safe page width, non-pausing in-game save/load menu controls, star-map canvas
construction, and save/load round-tripping with the versioned schema:

```powershell
.\play.ps1 -Headless -Test
```

The current suite is **869 checks, 0 failures**.

You can also regenerate the preview images:

```powershell
.\play.ps1 --screenshot            # flight view  -> _shot.png
.\play.ps1 --screenshot --dock     # station view -> _shot_station.png
.\play.ps1 --screenshot --dock --starmap   # graphical star map -> _shot_station.png
.\play.ps1 --screenshot --dock --npc-factory # view-only NPC example -> _shot_npc_factory.png
.\play.ps1 --screenshot --dock --market # market and limit orders -> _shot_market.png
.\play.ps1 --screenshot --dock --factory  # factory floor -> _shot_factory.png
.\play.ps1 --screenshot --dock --shipyard # ship models -> _shot_shipyard.png
.\play.ps1 --screenshot --menu     # main menu -> _shot_menu.png
.\play.ps1 --screenshot --intro    # opening character sequence -> _shot_intro.png
.\play.ps1 --screenshot --dock --story # storyline hub -> _shot_story.png
```

## Extending it

**Add a new ore or material** — append an entry to `data/items.json`:

```json
"ilmenite": {
  "name": "Ilmenite", "cat": "ore", "volume": 1, "value": 11,
  "color": "#5a4a5e", "desc": "FeTiO3, an alternative titanium ore."
}
```

To make it mineable, add the id to a belt weight table in `data/systems.json`.

**Add a recipe** — append to `data/recipes.json` with `"category": "refine"` or
`"fabricate"`, a `"time"` in seconds and an optional `"tier"` from 0 to 3. Add
`"requires_skill": "skill_id"` to gate it behind the skill tree. A blueprint with
`unlocks_recipe` lets research bypass that skill gate. Add `"requires_blueprint": "bp_id"`
for a hard research gate that is checked before the skill gate. The station UI picks the
recipe up automatically, shows its tier and scaled build time, and links locked rows to the
missing skill or research page.

**Add a system** — append to `data/systems.json` with `"planets"` and `"stations"` arrays,
belts, star colours, beacon position, local price modifiers, `"faction": "faction_id"`, optional
`"large_asteroids"` entries and `"unlocked_by": "astrogationN"`. Core systems can include
`"tier": "commerce"` or `"mining"` static stations; generated/deep-space systems should use only
the single survey relay generated by `galaxy_service.gd`.

**Add a faction** — append to `data/factions.json` with a name, colour, home system,
specialty and a `"ships"` roster (`miner`, `trader`, `fabricator` counts). NPC traffic and
market standing use the same file.

**Add a system event** — append to `data/events.json` with `weight`, `min_tier`, `duration`
range and `price_mods`. Keys can be `cat:ore`, `cat:refined`, `cat:component`,
`cat:commodity`, `cat:chemical`, `item:<id>` or a bare item id.

**Add a ship** — append to `data/ships.json` with an existing shape (`dart`, `drill`, `hauler`,
`arrow`, `cruiser`), stats, cost and required skills.

**Add a skill** — append to `data/skills.json`. Set `requires`, `tier`, point `cost`, effect
text and description. Code hooks exist for mining, piloting, chemistry, metallurgy, logistics,
fabrication, astrogation and command.

**Add a contract** — append to `data/contracts.json` with `type` set to `extraction`,
`processing`, `delivery` or `bounty`, plus item, amount, reward, reputation, a `time_limit` in
seconds and optional skill requirements. Bounty contracts use `"item": "kills"` and count kills
made after acceptance. The quick-turn bonus is rolled on acceptance.

**Add a ship module** — append to `data/modules.json` with `slot` (`weapon`, `shield`, `engine`,
`utility`), `cost`, optional `requires` (skill or blueprint ids) and an `effects` dictionary.
Supported effect keys include `weapon_damage`, `weapon_range`, `fire_rate`, `mining`, `cargo`,
`shield`, `speed`, `fuel`, `salvage` and `trade`.

**Add a factory-floor module** — append to `data/factory_modules.json` with a `category`
(`power`, `processor`, `port`, `storage`, `defense` or `belt`), `cost`, `materials`, `power`,
`defense`, `storage`, a colour and description. Processors need `"mode": "refine"` or
`"fabricate"`; ports use `"mode": "input"`, `"store"`, `"market"` or `"ship"`. The grid, palette
and simulation pick the new module up automatically.

**Add a blueprint** — append to `data/blueprints.json` with `research` point cost, optional
prerequisite blueprint ids, and one of `unlocks_recipe`, `unlocks_module` or `unlocks_ship`.
Recipes unlocked this way bypass their skill gate.

**Add a hireable officer or hauler** — append to `data/officers.json` or `data/haulers.json`.
Officer effects use the same keys as modules. Haulers need `cost`, `capacity`, `cycle` seconds
and optional `requires`.

**Add an anomaly** — append to `data/anomalies.json` with a colour, description, weighted loot
entries, credit/research ranges, hull-damage range and spawn `weight`.

**Add a campaign step** — append to `data/campaign.json`. Goal types: `mined`, `outposts`,
`contracts`, `systems`, `kills`, `modules`, `anomalies`, `system`. Rewards are
`credits`, `research` and `skill` points.

**Add contraband** — append to `data/contraband.json` with legal system ids, sale `multiplier`,
`fine` per unit and description. Add the matching item to `data/items.json` with
`"cat": "contraband"`.

**Add a locale** — append a language table to `data/locale.json`; `Loc.t(key, fallback)` picks it
up. The HUD, station tabs and section headers already route through localisation keys.

**Add an objective** — append to `data/objectives.json`. Goal types supported:
`mined`, `item`, `credits_earned` (all income), `sales_credits` (market sales only),
`outposts`, `skills`, `contracts`, `systems`.


---
[Back to README](../README.md)
