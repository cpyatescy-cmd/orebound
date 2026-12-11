# Roadmap and design notes

Pacing targets, reference-game comparisons and the completion status of the current design scope.

## Long-term economy and pacing

The balance pass targets three overlapping phases rather than a single short campaign:

- **Early (first 1–3 hours):** mining and simple refining fund the first hull, cargo pods and
  jump chart. Raw ore is deliberately low-value, while early contracts pay a premium.
- **Mid game (3–10 hours):** asteroid claims, a single outpost per system, the factory floor and
  researched components become the main income. Blueprints now cost **research points and
  credits**, so the tech tree competes with ships and station construction.
- **Late game (10+ hours):** deep-space claims, automated factory lines, logistics haulers,
  escorts and the Sovereign hull. Timed asteroid recovery scaled by system traffic, market
  saturation, jump costs, operating upkeep, repairs, fines and the one-factory-per-system cap
  prevent runaway growth.

Balance rules enforced by the test suite and the data files:

- every transformation recipe must add material value;
- static contracts must beat simply selling the same goods;
- factories pay scale-dependent upkeep per module, outposts and platforms add upkeep, and
  unpaid upkeep cuts production;
- market pressure responds to bulk sales, including automatic factory exports;
- haulers are capped at four, escorts at three, and one player factory per system;
- research and ship costs sit above the early-game income curve, while deep-space claims and
  high-tier modules remain long-term credit sinks.

## Feature pass against comparable games

This pass was checked against the public feature lists and wikis of **Astrox Imperium**
([Steam](https://store.steampowered.com/app/954870/Astrox_Imperium/)), **Starsector**
([official features](https://fractalsoftworks.com/)), **X4: Foundations**
([station/economy manual](https://wiki.egosoft.com/X4%20Foundations%20Wiki/Manual%20and%20Guides/X4%3A%20Foundations%20Manual/Station%20Building%20And%20Management/)),
**Factorio / Satisfactory**, **Elite Dangerous / EVE Online**, **No Man's Sky**
and **ΔV: Rings of Saturn**.

Implemented here:

- **Astrox Imperium / Starsector / X4** — living economies, factions, NPC traffic, trading
  and reputation. Added NPC miners/traders/fabricators, player-driven supply pressure,
  faction standing, faction wealth and an activity feed.
- **Starsector / X4** — events that create trade opportunities. Added timed system events
  with category and item price modifiers.
- **Factorio / Satisfactory** — production chains and buffers. Added timed refining and
  fabrication, station storage-backed crafting, and finite static resource nodes.
- **X4 / Factorio** — remote extraction logistics. Added large static asteroids, deployable
  mining platforms and automatic delivery to the player's factory station.
- **Factorio / The Crust / Satisfactory** — base industry. Added an expandable physical factory
  floor with directional conveyors and visible cargo, per-building buffers, manual machine
  recipes, power, raids, storage and base defenses.
- **X4 / Elite** — visible logistics. Added looping hauler freighters, ore barges and one-shot
  factory export ships with cargo tags.
- **Factorio / The Crust / Godot 3D** - immersive views. Added a 3D orthographic isometric
  factory floor.
- **Elite Dangerous / EVE / X4** — regional prices, contracts, star maps and standings.
  Prices now react to the player, NPCs and events instead of being static modifiers.
- **No Man's Sky / Starsector** — ship classes, scanning and progression. Retained five
  hulls, scan tags, skills and jump gates.
- **Starsector / Astrox / Elite** — danger and bounty hunting. Added pirate raiders, shields,
  forward weapons, kill bounties and bounty contracts.
- **Starsector / X4** — fleet command and fitting. Added officers, up to three escorts, and
  weapon/shield/engine/utility module slots with free refits.
- **Factorio / Starsector** — tech progression. Added blueprint research with prerequisites
  that unlock recipes, modules and ships.
- **Starsector / No Man's Sky** — exploration. Added deterministic scan-and-salvage anomalies
  with loot, research payouts and hazards.
- **Elite / EVE** — trade planning and smuggling. Added rolling price history, ranked routes,
  a black market, heat, customs scans, confiscation and fines.
- **EVE / Elite / Star Citizen** — exchange and risk. Added persistent limit orders with escrow
  and broker fees, a remote market board, real non-starter ship loss and one-shot hull insurance.
- **EVE / Elite / No Man's Sky** — online social. Added sector chat, direct messages, `/who`,
  `/me`, a session leaderboard, Fleet-tab player list and `/api/chat` / `/api/orders` feeds.
- **All commercial titles** — presentation. Added procedural SFX, gamepad bindings and
  English/Spanish localisation hooks.

### Gap audit — validated against comparable games

| Expected feature | Reference games | Current status |
| --- | --- | --- |
| Combat, pirates, bounty hunting | Astrox, Starsector, X4, Elite | **Implemented** — hostile raiders, shields, forward weapons, kill bounties, bounty contracts and combat HUD |
| Fleet command, escorts, officers | Starsector, Astrox, X4 | **Implemented** — hired officers with permanent effects, up to three combat escorts, fleet tab |
| Modular ship loadouts | Starsector, Astrox, X4 | **Implemented** — weapon/shield/engine/utility slots, thirteen modules, free refits from storage |
| Player factory floors / production grids | X4, Factorio, Satisfactory | **Implemented** - expandable grid with per-building buffers, visible belt cargo, manual machine recipes, refineries, fabricators, ports, storage and defenses |
| Factory power grid and base defense | Factorio, The Crust, X4 | **Implemented** — generators, live power demand/shortage, powered turrets/shields, raider fire, factory raids/damage/repairs and customs-risk reduction |
| Automated player logistics fleet | X4 | **Implemented** — purchasable haulers run repeat trade lanes and pay credits over time |
| Blueprint research / tech tree | Factorio, Starsector, X4 | **Implemented** - research points, ten blueprints, prerequisite tree, recipe/module/ship unlocks |
| Exploration, anomalies, derelicts | Starsector, Astrox, No Man's Sky | **Implemented** — deterministic scan-and-salvage sites with loot, research, hazards and permanent resolution |
| Narrative / quest chain | Starsector, Astrox | **Implemented** — eight-step campaign tied to existing systems and a campaign log tab |
| Price history, trade-route planner | Elite, EVE, X4 | **Implemented** — rolling per-system price history, trend indicators, ranked arbitrage routes and a discovered-system market board |
| Limit-order exchange | EVE, Elite | **Implemented** — persistent buy/sell orders, escrow, partial NPC fills, broker fees, slots and cancellation |
| Ship loss and insurance | EVE, Elite, Star Citizen | **Implemented** — non-starter hulls are destroyed, replacement Kestrel issued, 8% premium / 55% one-shot payout |
| Online chat and leaderboard | EVE, Elite, No Man's Sky | **Implemented** - sector chat, whispers, `/who`, `/me`, session leaderboard, Fleet list and API feeds |
| Manufacturing job queue | EVE, X4, Star Citizen | **Implemented** - active job plus five queued jobs with save/load persistence |
| Planetary colonies | EVE, NMS, X4 | **Implemented** - one colony per planet, three tiers, deterministic ore and passive storage delivery |
| Fleet formations and orders | EVE, X4, Starsector | **Implemented** - wedge/line/echelon/box formations with screen/attack/hold orders |
| Autopilot jump routes | Elite, EVE | **Implemented** - saved waypoint queues, portal homing and automatic folds |
| Corporations / guilds | EVE, Elite, No Man's Sky | **Implemented** - tags, invites, roles, shared credit bank and corporation chat on the host ledger |
| Player-to-player trade / posted contracts | EVE, Elite, Star Citizen | **Implemented** - host-brokered secure trade and escrowed supply contracts, with local fallback |
| Shared player order book | EVE, Elite | **Implemented** - host-owned escrowed buy/sell book with crossing-order matching |
| Corporation territory | EVE, Dual Universe | **Implemented** - fortify systems, control the highest-influence system and earn a jump discount |
| Smuggling, piracy risk, contraband | Starsector, EVE | **Implemented** — black market, contraband heat, customs scans, confiscation and fines |
| Audio, music, localisation, controller | All commercial titles | **Partial** — procedural SFX, full gamepad menu/grid navigation, and English/Spanish static UI text; no recorded music and dynamic generated strings remain English |
| Multiplayer | EVE Online | **Scaffolded** — direct host/client invite codes, eight-player capacity, unified online sessions with tier-gated PVP, remote ship proxies, headless dedicated server, admin console and server APIs; full state authority and central matchmaking remain future work |
| Galaxy scale, belts and claims | Elite, EVE, X4 | **Implemented** - 3.5x scaled systems with multiple planets, static core mining/commerce stations, named belt rings, communal Sol, purchasable asteroid claims and one player factory per system |
| Seed-based procedural frontier | No Man's Sky, Elite | **Implemented** — deterministic deep-space systems, high-risk tiers, deep-space jump charts and map positions |

The highest-value next slice is the host-authoritative economy layer: server-owned economy
ticks and persistent player factories, followed by faction-level territory conflict. The
long-term infrastructure goal remains a central authoritative backend.

See `docs/feature_comparison.md` for the full reference-game matrix and prioritised gap list.


## Roadmap-completion pass

The former roadmap items are implemented:

- **Belt logistics** — Belt Splitters alternate cargo between outputs, Belt Mergers
  provide priority merge points, and the floor reports a rolling `OPS/min` throughput figure.
- **Factory damage** — modules have individual health, partial efficiency, buffer loss,
  Repair Crew auto-repair and paid full repairs. Off-screen factories are raided on the
  same timer as the current system.
- **Physical logistics** — haulers get assigned `from → to` routes, cargo types, capacities
  and manifests; their income is the actual local buy/sell spread, and visible freighters
  carry the manifest tag.
- **Outposts** — one player-owned factory per system, upgrading through three tiers for storage
  and defense; Sol remains communal and outlying systems require asteroid claims for platforms.
- **Faction warfare** — faction patrol ships orbit hubs, engage raiders and turn hostile at
  very low reputation; blockades add jump risk and ambushes; raids scale with bad standing.
- **Deeper economy** — exchange stock is tracked per station, limits buying, is replenished by
  selling/time, and price charts are drawn in the Trade tab; shortage contracts are dynamic.
- **Exchange and risk** — persistent limit orders with escrow, partial NPC fills, broker fees,
  remote market data, real non-starter ship loss and one-shot hull insurance.
- **Online social** — host-relayed sector chat, whispers, roster/leaderboard commands, a Fleet-tab
  player list and `/api/chat` plus `/api/orders` snapshots.
- **Station upgrades** — Auto-Refinery, Storage Bay, Ore Sorter, Defense Grid, Trade Uplink and
  Repair Dock are now grid-placed factory modules rather than a separate menu path.
- **Presentation** - procedural ambient music, engine and explosion particles, layered ship
  models and detailed station models.
- **Ship fitting** — Deep Scanner, Twin Mining Laser and Autopilot modules; `P` toggles
  autopilot toward the current mining target.
- **Persistent UI** — window position, size and active tab are saved; reset from Settings.
- **Accessibility** — UI scale cycling, high-contrast labels, caption timing, music toggle
  and action rebinding.

Cloud saves and profiles remain explicitly out of scope.

## Design scope

The remaining boundaries are intentional art and product choices, not unfinished limits:

- Space flight and capital ships use a layered 2D top-down art style; the factory uses 3D for
  industrial depth.
- Audio is an original procedural score and SFX set rather than licensed music.
- Single-player remains the default; the multiplayer scaffold is playable on a LAN with invite
  codes, but account services, matchmaking and cloud saves/profiles are not included.
- Content is data-driven and finite; new items, recipes, events and modules are JSON additions.

## Roadmap status

**Complete except cloud saves and the central multiplayer backend.**

All ten local roadmap items - belt logistics, factory damage, physical logistics, outpost
progression, faction warfare, deeper economy, presentation, ship fitting, persistent UI and
accessibility - are implemented and covered by the test suite. The newer galaxy-scale, claims,
seed-based frontier, factory API, eight-player host/client/server scaffold, persistent
manufacturing queue, planetary colonies, fleet formations/orders, autopilot jump routes and
the host-authoritative corporation/trade/contract ledger, shared player order book and
corporation territory influence are also in place.

**Out of scope:** cloud saves and profiles (versioned cloud slots, Steam Cloud/WebDAV sync) and
a fully authoritative central multiplayer backend with matchmaking.
Content updates still use the versioned local save migration in `scripts/services/save_service.gd`.


---
[Back to README](../README.md)
