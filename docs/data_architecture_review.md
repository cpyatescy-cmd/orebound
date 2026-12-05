# Data Store and Content-ID Architecture Review

Status: review and targeted hardening pass.

## 1. Data stores in the current build

| Store | Location | Role |
| --- | --- | --- |
| Authored content | `data/*.json` | Items, recipes, objectives, systems, ships, skills, contracts, factions, events, modules, blueprints, hull upgrades, haulers, officers, anomalies, contraband, salvage, campaign, market, npc requests, factory modules, locale |
| Mods | `mods/`, `user://mods`, executable `mods/` | Data-only overrides and additions, merged by `mod_loader.gd` |
| Run save | `user://orebound_save.json` | Entire mutable run state |
| Clone backup | `user://orebound_clone_backup.json` | Manual snapshot |
| Runtime generated systems | `Game.generated_systems` + `DB.systems` | Seed-based deep-space frontier |
| Dynamic contracts | `Game.dynamic_contracts` + `DB.contracts` | Shortage contracts created during play |
| Runtime economy | `Game.market_pressure`, `market_stock`, `price_history` | Mutable market state |
| Trade orders | `Game.trade_orders` | Player limit orders and escrow |
| API snapshots | `/api/markets`, `/api/factories`, `/api/orders`, `/api/chat`, `/api/content`, `/api/mods` | Read-only external views |

The split between authored content and mutable save state is sound. JSON is appropriate for a
small data-driven game: readable diffs, easy modding, no engine-specific serialization, and no
editor dependency.

## 2. Is content actually data-driven?

**Definitions: mostly yes. Behaviour: partially.**

Data already controls:

- item stats, values, volume and categories
- recipe inputs, outputs, time, category, tier, skill and blueprint gates
- ship stats, costs, requirements, colours and shapes
- module and officer effect dictionaries
- skill prerequisites and now numeric effects
- blueprint prerequisites and unlock targets
- system layout, belts, ore weights, planets, stations, prices and gates
- contracts, events, objectives, anomalies, factions and campaign steps
- factory module costs, materials, categories, modes and upgrade effects
- market base prices and fuel price

Behaviour still hardcoded in GDScript includes:

- contract types (`extraction`, `processing`, `delivery`, `bounty`)
- objective goal types
- station visual roles (`hub`, `commerce`, `mining`, `outpost`)
- ship drawing/silhouette selection by `shape`
- factory port/belt behaviour by category and mode
- a special-case recipe grant for `mining_laser_mk2`
- UI copy and generated strings
- multiplayer/session rules

That is acceptable for a hand-authored game, but it means adding a new *kind* of content usually
requires code, while adding another instance of an existing kind is mostly JSON.

### Improvement applied

Skills were the biggest mismatch: their data contained only a display string, while the actual
modifiers were hardcoded in `Game.recalculate_stats`, `mining_multiplier`, `engine_multiplier`,
`fuel_multiplier`, `trade_multiplier`, `order_slots`, `storage_capacity` and
`ContractService.contract_slots`.

Skills now carry machine-readable `"effects"` dictionaries and the code aggregates them generically.
This also exposed a real bug: pilot training and drive upgrades were increasing fuel consumption
instead of improving efficiency. That is fixed, and the hauler's extra fuel tank is now ship data
(`"fuel_bonus": 30`) rather than a hardcoded ship ID check.

Core systems are now marked with `"core": true` in `data/systems.json`, and
`DB.core_system_ids()` derives the list instead of hardcoding a second copy.

## 3. Is finite string-ID content still the best mechanism?

**Yes for authored content, saves and mods. It should not be replaced with UUIDs or numeric IDs.**

Stable string slugs provide:

- readable save files and diffs
- mod authoring without generated identifiers
- stable references between recipes, items, skills, blueprints, systems and contracts
- deterministic procedural content when IDs are derived from seed and sequence
- easy debugging and API output

UUID primary keys would make authored content harder to read, harder to diff, and easier to
accidentally duplicate. They solve identity problems this game does not yet have.

The current model still needs guardrails:

### 3.1 Validation and collisions

The build now validates the merged content set and reports:

- malformed or empty IDs
- duplicate IDs in array-backed content
- missing item references in recipes, belts, prices, loot, markets and factory materials
- missing skill/blueprint/system/faction references
- unknown contract, objective, factory category or mode values
- non-numeric effect values

Warnings are printed at startup and exposed through `DB.content_warnings`, the admin `content`
command and `/api/content`.

### 3.2 Content hash for multiplayer

`ContentValidator.content_hash()` canonicalises the merged data and produces a SHA-256 hash.
`DB.content_hash` is sent in the multiplayer `hello` handshake. A peer with a different content
set is rejected before joining, which prevents unknown item IDs and divergent recipes in a session.

This is not anti-cheat. It is a compatibility check.

### 3.3 Mod namespace policy

Mods currently share one global ID namespace. Later load order wins silently. That is convenient
for intentional overrides but dangerous for accidental collisions.

Recommended policy:

- New mod content must use a stable prefix, for example `mymod_my_item` or
  `mymod:my_item`.
- Base content keeps unprefixed slugs.
- A mod that intentionally replaces base content must declare it in `mod.json`, for example
  `"overrides": ["coal"]`.
- The loader should warn on an undeclared collision.
- Cross-mod references should use the canonical stored ID, not a display name.

The current validator reports duplicate array IDs after merge, but dictionary-key overrides are
still silent by design. This is the next mod-loader improvement.

### 3.4 Rename and migration policy

Saves store IDs. Renaming an authored ID breaks old saves unless an alias exists.

Recommended:

- Add `data/aliases.json` mapping `old_id -> new_id` per content type.
- Run aliases in `SaveService.migrate()` before `Game.from_dict()`.
- Keep aliases for at least two major versions.
- Never reuse an old ID for a different item.

### 3.5 Derived and transient IDs

Use the right ID class:

| Content | ID strategy |
| --- | --- |
| Authored base content | Stable lowercase slug |
| Mod content | Stable namespaced slug |
| Seed-generated systems/sites | Deterministic derived ID from seed + index |
| Runtime shortage contracts | Monotonic saved counter or UUID, not wall-clock time |
| Trade orders | Monotonic integer sequence, saved |
| Multiplayer sessions | Random token/UUID |

Two non-deterministic fallbacks were removed in this pass:

- `galaxy_service._unique_id()` no longer falls back to `Time.get_ticks_usec()`; it uses a
  deterministic collision loop.
- `economy_service._generate_shortage_contract()` now uses a saved monotonic sequence via
  `Game.next_dynamic_contract_id()` instead of wall-clock time.

Generated systems and dynamic contract IDs are now reproducible from the saved seed/state.

### 3.6 Schema versioning

`SaveService.VERSION` exists for mutable saves. Authored content has no schema version or manifest
header. Recommended:

- Add a small `data/content.json` manifest with `schema_version`, `game_version` and optional
  content-pack metadata.
- Include the schema version in the content hash or save metadata.
- Validate required fields per content type rather than relying on defaults.

## 4. Remaining hardcoded behaviour worth moving to data

Priority candidates:

1. **Recipe grants** - replace the `mining_laser_mk2` special case with an optional
   `"grants": { "upgrades": { "mining": 1 } }` or a generic effect action.
2. **Contract actions** - data-defined reward, cargo consumption and completion effects instead of
   `type ==` branches.
3. **Objective goal handlers** - a registry of goal types rather than a growing `if/match`.
4. **Station roles** - accent colour, model family and service list in station data.
5. **Ship visuals** - already keyed by `shape`, but shape handlers remain code.
6. **Factory port/belt behaviours** - category/mode is a good start; a data-declared action list
   would allow new port types without code.

Do not move everything at once. Definitions that are stable and frequently extended (items,
recipes, skills, effects, systems, achievements) benefit most.

## 5. Recommended direction

1. Keep JSON and stable string IDs.
2. Keep the validator and content hash.
3. Add mod namespaces and explicit override declarations.
4. Add an alias migration table before the first public content rename.
5. Move repeatable behaviour into data only where it removes special cases, not for its own sake.
6. Add a CI/headless `--validate-content` mode that fails on warnings.
7. Keep generated and transient IDs deterministic and saved.
8. Split account/profile/settings data from run state when cloud saves are added.

## 6. Verdict

The content model is still the right one: **finite, stable, human-readable IDs backed by JSON**.
The problem was not the ID mechanism; it was the absence of validation, compatibility checks,
override policy, alias migration and declarative behaviour in a few areas. The validator, content
hash and skill-effect data close the highest-risk gaps without replacing the content store.

See `docs/account_linking_requirements.md` and `docs/steam_integration_requirements.md` for the
next platform layer.
