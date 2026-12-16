# Gameplay and systems

Orebound is a top-down space mining and factory sandbox. This page collects the detailed systems reference that used to live in the main README.

## Station interface

### Station tabs

| Tab | What it does |
| --- | --- |
| **Refine** | Refining feeds one shared production queue. Every recipe has at most four inputs, one each from the **metal**, **mineral**, **catalyst** and **special** ore roles, and all of those ores are abundant in tier-0 systems. Any coal requirement can also be met with **coke at 0.3 units per coal** (rounded up), so a hot coke stock can replace raw coal. Jobs are timed by recipe difficulty. The active recipe is pinned above the scrolling recipe list with its progress bar and an **ADD RUN (+1)** button whenever the remaining materials allow another run on the current job; below it up to five queued requests wait horizontally, and clicking the same recipe again adds runs to its existing queued request instead of creating another queue entry. Queued jobs are saved with the run. Ready recipes sort to the top, and cargo plus station storage both count as inputs. If you undock before a refine finishes, the output is delivered to that system's station storage; overflow is auto-sold at the local market. NPC stations charge a credit fee per run; player outposts refine for free. |
| **Fabricate** | Fabrication uses the same shared queue and the same four-role structure at the component level: metal, mineral, catalyst and special parts. Tier 0 builds the early ship chain (hull plates, circuits, thrusters and a larger hull); tier 1 introduces the Outpost Kit and platform construction. Timed builds, ready recipes first; the active recipe stays pinned above the scrolling list with **ADD RUN (+1)** while materials allow, and **TRACK** pins a fabrication recipe's requirements to the flight HUD. NPC stations charge a credit fee per run; player outposts fabricate for free. |
| **Market** | Buy and sell local goods in separate **BUY** and **SELL** tabs. The SELL tab lists both ship cargo and this station's storage, so stored stacks can be sold without withdrawing. Prices react to your trades, NPC faction traffic and active system events. Faction standing adjusts the spread, and the controlling faction's territory sales tax is shown as a separate line with gross, tax and net proceeds. A **Black Market** section trades contraband at a premium and raises system heat. Limit orders let you post bids/asks with escrow, broker fees and partial fills. |
| **Storage / Cargo & Storage** | Ship hold and per-system station storage in one page: both capacities and values, deposit/take 5 or all, jettison one stack or a single unit into space (recover with `R` near the canister), platform deliveries, and direct cargo handoff to another pilot in the same system. On desktop a standalone movable/resizable **CARGO & STORAGE** window can open beside the station with grid/list views, procedural item icons, detail tooltips and drag-drop transfers; its position, size and view mode persist. Mobile keeps the inline page. Storage capacity grows with skills, discovered systems, outposts, Storage Bay modules and **purchased +150 expansions**. |
| **Agency** | Shows the current system's controlling faction and sales-tax rate, reward multipliers, every faction's territory count, tax, trade bonus and standing, plus fixed exploration sites known in the current system with depth and scanned state. |
| **Corporation** | Found and upgrade a player NPC corporation, review rotating station applicants and their salary asks/floors, hire or counter-offer, manage fighter and mining pilots, assign spare hangar hulls, cycle fighter escorts onto miners, accept pay demands, dismiss pilots and read the corporation log. |
| **Fleet** | Hire officers for permanent bonuses through a station-specific rotating roster. Hired officers appear in a separate payroll list with **DISMISS**, while the local **Available Officers** list refreshes every five minutes. Commission up to three combat escorts and buy logistics haulers that run automated trade lanes. In multiplayer it lists online pilots and the session leaderboard. |
| **Story** | The three-arc storyline hub: current chapter and objective for **The Quiet Signal**, **The Cinder War** and **The Freeholder Ledger**, accept/turn-in story operations, make ending decisions, review war fronts, inspect station needs and deliver supplies, and read every recovered codex entry. |
| **Shipyard** | Buy and switch between five detailed hulls with live model previews, install permanent upgrades, buy hull insurance, and check outpost / platform supplies. The top of the page starts with **REFUEL**: type a credit amount to see the units added, resulting tank percentage and exact cost live, or press **FULL (100%)** to fill the tank. The owned-hull list shows only the current ship plus hulls stored at this station; hulls stored elsewhere stay there until you return. Hull upgrades live in a separate **Upgrades** sub-tab. |
| **Upgrades** | Twelve tiered hull upgrade lines, from core cargo/mining/drive modules through hull plating, fuel injectors, salvage manipulators, shield capacitors, targeting arrays, deep scanners, weapon calibration, trade computers and reinforced frames. Higher tiers require skills, while some lines accept a researched blueprint alternative. |
| **Outfitting** | Fit weapon, shield, engine and utility modules into slots. Each module changes live stats; removed modules stay in storage for free refits. It now lives under the **Shipyard** category. |
| **Factory Floor** | An expandable 16 x 9 to 28 x 16 physical production grid with a **3D isometric view** and 2D fallback. Place generators, refineries, fabricators, directional conveyors with visible cargo, ore inputs, market/store/freight outputs, storage racks, turrets and shields. Hover a module (or hold it on touch) to see its name. Station-wide upgrade modules are built here too. Per-building buffers, power, raids and base defense are simulated live. |
| **Research** | Unlocks after the **Foundations** campaign step (first outpost). Spend research points from anomalies and campaign steps on blueprints that unlock recipes, modules and ships. Research points can also be funded with credits. |
| **Trade** | Live arbitrage routes between discovered systems, a remote market board with per-system buy/sell/stock/trend data, plus recent sell-price history for local commodities. |
| **Skills** | Unlocks after the **First Light** campaign step (mine 25 ore). Spend points earned from objectives and contracts on recipes, hulls, cargo/storage and jump routes once you have left the Sol starter system (Jump Navigation I can be learned in Sol to chart the first route). While any skill points remain unspent, the sidebar border around **Skills** throbs gold. |
| **Contracts** | Five type sub-tabs — **Extraction**, **Processing**, **Delivery**, **Bounty** and **Storyline** — each showing active, available and history for that contract type. Each job carries a **DANGER** rating computed from the contract tier, system risk, required skills and your current hull, shields, modules, skills, upgrades and fitted equipment. Beat the quick-turn window for bonus credits, then press **TURN IN**. |
| **NPC Requests** | Nearby faction ships randomly hail you with time-limited trade offers or direct contract requests. Trade offers buy from or sell to your hold at a negotiated price; contract offers can be accepted into the normal contract tracker. Each hail shows **ACCEPT**, **DECLINE** and an expiry timer. |
| **Star Map** | Two sub-tabs, **Galaxy** and **Local System**, pinned above a map that fills the rest of the window; both zoom with the wheel or pinch. The clickable galaxy map shows discovered systems with name, faction, ores, prices, risk, events and ownership; uncharted systems stay hidden until a jump reveals them. Drag with the left mouse button or touch to pan while zoomed, click/tap a system to inspect it without moving the view, and double-click/double-tap a system to open its local system view. The selected system, tier, risk, ores, belts, jump cost, claims and factory status plus **SET/CLEAR DESTINATION** and **JUMP** controls sit in the right-hand rail. **Local System** maps the selected star, planets, stations, large asteroids, scanned asteroids (ore colour; hover for composition), unscanned asteroids (grey rings) and jump points, with no ships shown. Click/tap a station or asteroid to inspect it; unscanned rocks hide their ore composition until an **R** scan reveals it, and stations or asteroids can then be set as a saved flight destination; an on-screen arrow points to it with distance, or shows a jump prompt for another system. Asteroid claims appear as green markers and player-owned factories as gold `PLAYER` markers; a filterable legend toggles core/deep-space/claims/property/pins. Right-click drops or removes a navigation pin. A selected local destination (station or asteroid) is highlighted in flight with a pulsing gold ring/beacon in both 2D and 3D views, a matching HUD ring and distance label, and a pulsing marker on the minimap. Seed-based frontier systems appear beyond the five core stars. |

The station window uses a **command bar** along the top: **Industry** (Refine / Fabricate with a shared production queue, Factory Floor), **Market** (Market, Contracts, Trade), **Storage** (Cargo & Storage), **Shipyard** (Shipyard, Outfitting, Upgrades, Fleet) and **Navigation** (Star Map). Clicking a category opens its second-level sub-tab bar. Personal pages (Skills, Research, Story) open from the pilot avatar at the top of the mission log, which also switches the pilot portrait. The Factory Floor is always visible: communal hubs show a **read-only NPC example layout** with belts, buffers and module examples, while player-owned outposts are fully editable.

The station header keeps the current fuel readout with a **LOW FUEL** warning under **DEPART** whenever the tank is below 50%, so the warning stays with the departure control.

Refining/fabrication rows are compact; process and description live in tooltips. Each industry tab
has a **SEARCH** bar that filters recipes by name, process, input or output, with a clear button and
a no-match state. Recipe rows also show **CRAFT INPUTS** links for any ingredient that has its own
recipe, so intermediate components such as hull plates, circuits and thrusters can be traced
directly to their manufacturing step. Each recipe has a **TRACK** checkbox that feeds its
requirements into the mission-log tracked-build panel, and locked recipes link directly to the
missing skill. Tracking a refining recipe also resolves its inputs to base ores and shows gold
direction arrows to asteroids carrying them, with matching pulses on the minimap. Credit-gated buttons show a “need X more credits” tooltip; refinery and fabrication
rows at NPC stations list their per-run fee, while player outposts are free. Refine rows that would
need intermediate steps show **MULTISTAGE** and combine those steps at a 10% discount. The Trade planner selects
any resource/consumable discovered or traded in known systems and charts its local price. The
station header **MENU** button toggles the in-game menu while docked.

The bottom **system news ticker** now scrolls continuously, keeps its position when event countdowns update, and shows a quiet “system news / no active events” feed instead of disappearing. On touch layouts it is hidden because the thumb controls own the bottom edge; the status panel and mission log still carry event and objective state. On desktop the right-side **MISSION LOG** stays above the station window and splits into **Objectives / Contracts / Campaign / Story** tabs. The Story tab shows only the next unlocked or active story mission, so later arcs such as the Cinder War stay hidden until triggered. A fixed progress line sits above a clearer footer for REP, learned skills, unspent points and active contract slots. On phones it collapses to a header and is hidden while docked. While docked it switches to a combined panel showing current objectives, active contracts, the current campaign step and the active story mission. The HUD carries a **PROPERTY** line with outpost slots, asteroid claims, online platforms and shipped ore, and player-owned outposts use gold markers on the minimap and star map.

The game opens on a main menu with **New Game**, **Continue**, **Load Saved Game**, **Options** (language, music, display mode, UI scale), a callsign/seed field, **HOST SESSION**, **JOIN** by invite code and **Quit**. **New Game** opens a pilot-portrait picker with a pilot-name field first (rolling a random rendered portrait; **START RUN** plays a full-screen loading splash), so the avatar for the run is chosen before the galaxy is generated; the same portraits can be changed later from the pilot avatar on the mission log. In flight, **Esc** toggles an in-game menu with **Save Game**, **Load Saved Game**, **Clone Backup**, **Restore Backup**, options and **Quit to Title Screen**; the same menu is available from the station header while docked, and **Esc always opens it instead of departing the station**. Opening it globally pauses the simulation, including background build/economy/platform timers, and ship controls stay locked until it closes; closing it restores the previous paused state (flight resumes, or the station stays paused). A local HTTP API runs at `http://127.0.0.1:8787`; open `web/market.html` for live prices and `web/factory.html` for factory/outpost production and server data. Debug builds expose an **F10** developer context menu for invulnerability, funds, resources, system changes, ships, outposts and stations.


### Flight map, cargo and collision rules

Press **M** in flight (2D or 3D) to open or close the paused full-screen local system map; the same map still opens by scrolling out at maximum flight zoom. A **SHIP CARGO** panel in the map shows used and free capacity plus every carried item stack. The mission log now shows the selected objective's required resources as a compact list whose counts include both ship cargo and the current system's station storage, replacing the long hint paragraph. Hostile wreck salvage that will not fit in the cargo hold is dropped as recoverable cargo pods at the kill site instead of being lost. Solid objects no longer clip: stations, anomalies, asteroids and ships use matching collision footprints and 3D model scales, stations and anomalies stop the ship, moving ships separate from each other and clear obstacles, and cosmetic debris only spawns in open space. System planets are individually textured from generated albedo/normal/roughness maps, with matching pre-lit 2D disc sprites, 3D atmosphere shells and slow rotation.

## Ship and station art

The player ships and stations are layered procedural top-down models: angular armour plates,
panel seams, greebles, twin-prong capital bows, glowing engines, segmented industrial rings,
solar wings, processing blocks, docking bays and defense turrets. They are original geometry
inspired by industrial top-down sci-fi concept boards rather than imported image assets.

## The real-world material chain

Every recipe in `data/recipes.json` is annotated with the actual process it models.

| Input | Process | Output |
| --- | --- | --- |
| Coal | Coking (destructive distillation) | Coke |
| Limestone + Coal | Simplified Solvay calcination | Soda Ash |
| Soda Ash + Limestone + Water | Causticization | Sodium Hydroxide |
| Hematite + Coke | Blast furnace `Fe2O3 + 3CO → 2Fe + 3CO2` | Iron |
| Iron + Coke | Basic oxygen steelmaking | Steel |
| Steel + Chromite + Pentlandite | Alloying (>10.5% Cr, Ni-stabilised) | Stainless Steel |
| Bauxite + Sodium Hydroxide | Bayer process | Alumina |
| Alumina + Coke | Hall–Héroult electrolysis | Aluminium |
| Chalcopyrite + Coke | Roast and smelt | Copper |
| Quartz + Coke | Carbothermic reduction | Silicon |
| Silicon | Czochralski crystal pulling | Silicon Wafer |
| Rutile + Coke + Chlorine | Kroll process | Titanium |
| Ilmenite + Coke | Electric arc smelting | Titanium + Iron |
| Quartz + Soda Ash + Limestone | Float glass | Glass |
| Ice | Melting | Water |
| Water | Electrolysis | Hydrogen + Oxygen |
| Methane Clathrate | Clathrate dissociation | Methane + Water |
| Wafer + Copper + Glass | Photolithography | Circuit Board |
| Lithium + Cobalt + Copper | Cell assembly | Battery Cell |
| Titanium + Copper + Iridium | Doped crystal growth | Superconductor |
| Hydrogen + Platinum + Iridium | Catalyst assembly | Fuel Cell |
| Circuit + Superconductor + Glass | Cryogenic lithography | Advanced Circuit |
| Steel + Aluminium | Composite layup | Hull Plate |
| Stainless + Titanium + Circuit | Precision assembly | Ion Thruster |
| Iridium + Platinum + Titanium | Vacuum arc melting | Iridium Alloy |
| Thruster + Superconductor + Fuel Cell | Drive integration | Ion Drive Mk II |
| 6 Hull Plates + 4 Circuits + 2 Thrusters | Flat-pack construction | **Outpost Kit** |

Ore distribution is spatial *and* interstellar, so progression is geographic too.

### Star systems

| System | Tier | Faction | Character | Key resources / market |
| --- | --- | --- | --- | --- |
| **Sol Belt** | 0 | Concord Mining Guild | Home system, established hub | Hematite, coal, quartz, chalcopyrite, bauxite, ice; expensive food/medicine |
| **Proxima Centauri** | 1 | Freeholder Collective | Red-dwarf frontier, agricultural colonies | Cobalt, lithium, methane clathrate; cheap food, dear medicine |
| **Vega Reach** | 2 | Cinder Syndicate | Blue-giant industrial foundry | Rutile, ilmenite, chromite, platinum; cheap machine tools, dear luxuries |
| **Tau Ceti** | 3 | Concord Mining Guild | Metal-poor, exotic platinum-group seams | Iridium, platinum, cobalt; cheap medicine, expensive food |
| **Outer Rim** | 4 | Freeholder Collective | Uncharted volatile fields and unstable rocks | Methane clathrate, rare earths, iridium, diamonds; luxury prices |

Rarer ores are harder to cut. An asteroid now holds **one to three ore patches** — a single
deposit is a small rock, two is medium, and three is a large rock with separated deposits. Its
composition is hidden until you scan it with **R**; scanned patch data is stored in the save.
Press **E** near a rock to enter the **Mining View**: a rotating asteroid with visible patches,
a mouse/touch-aimed laser, live cargo and patch depletion. Extract every patch and the rock
implodes and is cleared from the world.

Flying into an asteroid now damages the ship. The impact uses the speed driven into
the rock: glancing contact is harmless, while a fast head-on collision is heavy. Shield
absorbs the hit first and the remainder cuts into the hull; collisions do not trigger the
combat docking lock.

Mining drones fitted to the hull orbit the mining-view asteroid with extraction-cycle progress
rings in both the 2D mining view and the 3D voxel mining presentation; the ring fills as the
current extraction cycle advances toward the next extracted unit and shifts to gold when
cutting a volatile ore patch.

Aiming outside the coloured ore patches cuts **stone** from the asteroid body. Stone is a bulk
resource: refine three units into two **limestone** at a station, giving a second supply route
for flux, glass and ceramics. Cutting stone is risky. Every unit can start a fracture, and
structural instability accumulates on that asteroid. At **75%** the mining view shows a collapse
warning and the cracks glow red; at **100%** the rock collapses even if ore patches remain.

**Volatile asteroids** (ice, coal, methane clathrate) build pressure while the beam cuts a
volatile patch. The red pressure gauge warns you; release fire to vent safely. If you keep the
beam on too long the pocket bursts, damaging the hull and sometimes yielding bonus gas. The old
distance-based blast falloff still applies to legacy/NPC mining. A hull breach returns you to
dock and costs your cargo.

Depleted belt rocks recover on a timer. The timer shortens as more NPC and player ships operate in
the system: one ship uses the base 120-second recovery, while busier systems recover proportionally
faster down to a 30-second floor. Depletion and remaining recovery timers are saved, so belts do
not refill by reloading.

### Galaxy scale, belts, claims and the frontier

Systems are built at **3.5x world scale** with multiple planets, visible named **belt rings** and dense asteroid
clusters, so crossing a system takes real flight time and a hull feels small against a star. Core
systems also contain static **mining and commerce stations**; unexplored/deep-space systems only get
their survey relay. Each belt is a defined physical area with its own ore mix rather than a thin ring
of props.

- **Sol is communal.** It has no asteroid claims and no player-owned factories.
- Every outlying system is **claimable space**. Buy an exclusive asteroid claim from the Star Map,
  then anchor a mining platform on that site. Claims are saved and cost scales with the reserve.
- A system can hold **one player-owned factory/outpost**, enforced in both the world and the UI.
- Beyond the five hand-authored core systems, a **seed-based procedural frontier** generates eight
  higher-risk deep-space systems. The same seed always produces the same names, belts, ore bodies,
  prices and map positions. Deep-space charts are unlocked by `astrogation5` through `astrogation7`.
- The Star Map is a real canvas: discovered systems reveal full intel, while uncharted systems
  stay hidden until you jump. The current system, jump lanes and claimable status are drawn
  directly on the map.

Every system now has a physical **jump portal** at the charted edge, marked on the local map.
It is guarded by a **Bastion** station and patrol ships. Fly inside and press **J**:
- if the Star Map has a system destination set, the portal jumps straight there;
- otherwise a destination list opens, showing every charted route, its credit cost and any
  missing skill or fuel requirement.
Bastion patrols also sweep the local belts between waypoints rather than sitting at the hub.

Player-facing jumps (portal, Star Map, station Star Map and autopilot waypoints) use the warp
sequence: about **2 seconds of spool-up**, a **~1.2 second streak tunnel**, then an arrival fade
in the new system. The ship exits **3000 simulation units** short of the destination hub facing
it at the current top speed; the HUD shows live remaining distance and clears the warp prompt
once you reach the hub. Normal credit and fuel jump costs are charged once when the tunnel
completes.

### Large static asteroids and mining platforms

Each system has one or more **large static asteroids** on the radar — massive ore bodies that a
ship's beam cannot cut. Fabricate a **Mining Platform**, fly alongside the asteroid and press
**B** to anchor it. In claimable outlying systems the site must be **claimed** from the Star Map
first; Sol remains communal. The platform then works the deposit automatically:

- each platform has a finite **reserve**, a primary ore and an optional secondary ore;
- a production cycle ships ore directly into the system's station storage (the frontier outpost
  if you founded one, otherwise the local hub);
- platforms keep producing while you are docked or flying elsewhere in the system, and their
  reserves, output totals and online state are saved;
- deliveries stop when the reserve is exhausted or station storage is full.

### Living economy, factions and events

`data/factions.json` defines five powers: the lawful **Concord Mining Guild**, **Freeholder
Collective** and **Cinder Syndicate**, plus hostile **Rustjaw Gangs** and **Hollow Syndicate**.
Every system has an owner and visible faction traffic. NPC miners, traders and fabricators fly
independently, cut rocks, buy and sell cargo and run production. Their actions feed the same
supply/demand model as yours.

- **Territory sales tax** is charged in every system (Concord 4%, Freeholders 3%, Syndicate 6%,
  Rustjaw 10%, Hollow 8%) and shown as a separate line in market/trade quotes and sale toasts.
  The SELL price is net after tax. Ten deterministic **pirate outposts** are spread across
  frontier systems by the shared galaxy seed; they are dockable stations offering repair and
  trade and are host-seed-authoritative in multiplayer.
- **Hostile contacts** start unidentified on the HUD as unknown contacts at range or until the
  tracking timer runs out; scan with **R** to identify the ship and faction. Enemy health bars
  in the 3D view stay hidden until a contact is identified.

- **Prices are stateful.** Buying raises the local price; selling depresses it; both drift back
  toward the system baseline over time. NPC traffic applies smaller pressure.
- **Faction standing** rises as you trade and adjusts buy/sell spreads. The Market and Star Map
  show your standing.
- **System events** such as Ore Glut, Refinery Fire, Water Crisis or Pirate Blockade spawn on a
  timer, last roughly **4–10 minutes**, and multiply prices by category or specific item.
  Events are saved. Spawn spacing is tuned so players can reach a market and act before the
  opportunity closes.
- The Market tab shows a live faction activity feed and a **SYSTEM EVENTS** card per active
  event with its price/jump-risk effect, description and exact time remaining.

Timed builds and platform production continue to tick while the station window is paused, so
you can start a batch and watch the progress bar fill. The in-game menu is a true global pause and
freezes those timers too until it closes.

### Exchange, insurance and online social

The **Market** tab now includes a persistent limit-order book:

- **Buy orders** reserve credits at your limit price plus a 2% broker fee (minimum 2 cr).
  Sell orders reserve the cargo and charge the same fee.
- Orders can be cancelled in the same system. Buy escrow is refunded; sell cargo is returned
  if there is room in the hold. The broker fee is not refunded.
- Marketable orders fill in partial chunks every 8 seconds against the local NPC exchange.
  A buy that crosses the NPC ask pays the ask or better and refunds the difference; a sell
  that crosses the NPC bid receives the bid or better.
- Six order slots are available, with +2 from Contract Broker and +2 from Trade Mastery.
- Orders, escrow and sequence numbers are saved with the run.

The **Trade** tab adds a **remote market board** for the selected commodity across every
discovered system, with local buy/sell prices, exchange stock, trend and margin versus the
current system.

Hull loss is now real for non-starter ships: a hull breach destroys the current hull, issues a
replacement Kestrel, loses cargo and returns you to dock. The **Shipyard** sells one-shot hull
insurance for 8% of the hull value that pays 55% if that ship is destroyed. The starter Kestrel
is self-insured, so a policy cannot be farmed for free credits.

Multiplayer adds **sector chat**: press `T`, type, and press Enter. Commands are `/help`, `/who`,
`/leaderboard`, `/w <pilot> <text>` and `/me <action>`. Chat sits in the bottom-left corner and
can be collapsed with its minimize button; it stays visible and can be opened while docked,
anchored to the bottom-left corner of the station UI. Admin broadcast messages are labelled
`[Server-Admin]`. The Fleet tab lists online pilots and the session leaderboard, and
`/api/orders` plus `/api/chat` expose exchange and social snapshots. See
`docs/feature_comparison.md` for the full comparison and the remaining gap list.

### Social ledger: corporations, contracts, trade and territory

The **Ledger** tab under **Market** runs in one of three modes: **LOCAL** in single-player,
**SERVER** on a player host, or **CLIENT** when connected to a host or dedicated server. The host
owns the ledger in multiplayer; clients send requests and receive authoritative snapshots.

- **Corporations** - found a corporation with a name and 2-5 character tag, invite pilots in the
  same system, accept invites, leave, and promote members to officer. All members share a
  corporation credit bank and a corporation chat channel.
- **Player contracts** - post a supply contract for an item, quantity and credit reward. The
  reward is escrowed. Another pilot accepts, delivers the cargo, and the host ledger clears the
  reward and cargo. Posters can cancel open contracts for a refund.
- **Secure trade** - propose a credit-for-cargo trade to another pilot in the same system. The
  buyer's credits and the seller's cargo are held by the host, then swapped atomically on accept
  or refunded on decline/expiry.
- **Shared order book** - place escrowed buy and sell orders in the current system. The host
  matches crossing orders and clears credits/cargo atomically; orders can be cancelled for a
  refund.
- **Territory** - a corporation can spend 500 cr from its bank to fortify the current system.
  The corporation with the highest influence controls it, and members receive a 10% jump
  discount into a controlled system.

The host ledger prevents double-spending of escrowed assets, but it is not a full anti-cheat
layer: clients still report their own cargo and credit totals, so the model assumes a trusted
LAN/co-op group. A dedicated server persists the ledger to
`user://orebound_server_ledger.json`; a player host includes it in the normal save.

### Skills, ships and storage

- Objectives and contracts award **skill points** and reputation.
- The opening objective chain is a five-part tour of the tier-0 system, and each step names
  the station tab, the inputs it needs and the ore value behind an upgrade:
  1. **Basic industry** - mine coal, hematite and a special ore, refine coke, iron and steel,
     gather the steel, ceramic insulator and carbon composite for a hull plate, then fabricate
     the plate, a circuit and a thruster. The gathering step spells out the alumina, limestone,
     methane ice and coke needed for the intermediate components.
  2. **Basic upgrades** - fit a cargo pod, a mining array and a weapon, with each module's
     ore value shown before you spend credits.
  3. **Hull licenses** - buy an S-class mining or combat license; the branch is your choice.
  4. **Trade run** - stockpile ore and earn credits from sales to build a working fund.
  5. **New ship and departure** - acquire a second hull by credits or mined components, then
     take the mining-speciality or combat-speciality route and learn Jump Navigation I to
     chart the first route out of the starter system.
- The Outpost Kit and platform deployment remain tier-1 goals after the intro, once
  **Precision Fabrication** is learned.
- The **Skill Tree** unlocks after the **First Light** campaign step (mine 25 ore).
- Skill points cannot be spent until you leave the **Sol** starter system and discover another
  system. **Jump Navigation I** is the exception, since it charts the first route out; points
  earned before then are retained.
- **Blueprint Research** unlocks after the **Foundations** campaign step (deploy your first
  outpost). Points earned while a tree is locked are retained and become spendable on unlock.
- Jump Navigation I–IV unlock Proxima, Vega, Tau Ceti and the Outer Rim.
- Flight Certification unlocks the **Prospector Mk II**, Advanced Piloting unlocks the
  **Bastion Hauler**, and Fleet Command unlocks the **Wraith Interceptor** and
  **Sovereign Flagship**.
- Station Warehousing and Cargo Logistics increase storage/cargo capacity. Storage also grows
  with every newly discovered system and every outpost you found.
- Owned hulls are stored per station. The shipyard lists the current hull plus hulls stored at
  that station; buying a new hull stores the previous one at the purchase station, and selecting
  a stored hull swaps the two. Hulls stored elsewhere are not listed until you return.
- Each system has its own storage, outposts and asteroid depletion timers, all saved.

### Officer rotation

Each station and system rolls its own **Available Officers** roster from the officer pool.
The roster is stable for five minutes, then rotates; the seed includes the station key and
galaxy seed, so different stations show different candidates. Hired officers are removed from
every local roster and listed separately under **Hired Officers** with their bonuses and a
**DISMISS** button. Dismissing removes them from payroll; they can return in a future rotation.

### Cargo manifest, station storage, jettison, transfers and Cargo & Storage window

The combined **Cargo & Storage** page lists every item in your own hold with its tier, category,
unit volume, total volume and appraised value, plus everything stored at the current station.
Each hold row can deposit five units or the whole stack into station storage, or jettison one
unit or the whole stack into space as a recoverable cargo canister; fly close and press **R** to
recover it, subject to free cargo space. Station rows take five units or the whole stack back
into the hold. Storage capacity grows with navigation, surveying, outposts, Storage Bay
modules and up to eight purchased `+150` storage blocks, and automated platform deliveries
appear in the same page.

In multiplayer, the page also offers a direct transfer form for another pilot in the same
system. The sender's cargo is reserved immediately, the recipient accepts as much as fits, and
any excess is returned to the sender. A failed or timed-out transfer refunds the cargo. Transfers
run through the host relay and are rejected if either pilot is offline or in another system.

### Contracts

Contracts are data-driven in `data/contracts.json`:

- **Extraction** — mine a quota of a specific ore, or supply it from your ship or current station storage.
- **Processing** — fabricate or refine a specific item.
- **Delivery** — bring goods to a named system and turn them in at the station.

Every contract now has a `time_limit` in seconds. Accepting one starts a deadline and rolls a
random **quick-turn bonus** (15–45% of the reward) that is paid if you turn the job in before
half the timer expires. Work never completes automatically: extraction/processing jobs show
**READY** when the quota is met, and delivery jobs are only turnable at the target station with
the goods aboard. Extraction quotas are met from carried ore or current-system station storage
and the goods are handed over on turn-in; they no longer count lifetime ore that has already
been sold or refined. Expired contracts move to the failed list and cannot be reaccepted. The
Contract Broker and Trade Mastery skills add contract slots and a sales bonus. Two **bounty**
contracts track kills made after accepting the job.

The station **Contracts** page splits the board into **Extraction**, **Processing**,
**Delivery** and **Bounty** sub-tabs. Each tab shows its own active jobs, open offers and
completed/failed history, while the tab labels carry active/open counts. The board summary
(slots, completed, failed and reputation) lives in the mission log's personal-info pane, not
on the contract page. The selected tab is remembered in the UI layout and survives station
rebuilds and save/load.

Each contract row now shows a colour-coded **DANGER** rating from **LOW** to **EXTREME**. It
combines the contract tier, system risk, amount, item tier and missing skill/blueprint gates
with the player's current readiness: hull, shield, fitted modules, officers, relevant skill
branches, cargo capacity, mining, engine, fuel, weapons and unlocked recipes. Missing requirements
are listed explicitly, and improving skills or equipment lowers the rating immediately.

### NPC ship requests

Faction ships in the same system can hail the player with a time-limited request. The offer
comes from the nearest NPC miner, trader or fabricator and is drawn from
`data/npc_requests.json`:

- **Trade offers** buy cargo from the player at a premium, or sell cargo at a discount.
- **Contract offers** create an extraction, processing, delivery or bounty job directly in the
  normal contract tracker. The offer must fit a free contract slot.

The hail panel shows the ship, price/reward, remaining time and **ACCEPT** / **DECLINE**
buttons. Accepted trades update cargo, credits, faction standing and market pressure; accepted
contracts start their deadline and quick-turn bonus. Docking or jumping clears an active hail.
Offers have a cooldown and expire if ignored.

### Combat and piracy

Pirate raiders now spawn in every system and will close and fire on the nearest target: you,
faction NPC ships, patrols or escorts. Your ship has a regenerating **shield** and a forward
weapon whose behaviour follows the fitted class (gun, missile, plasma or drone):

- press **Space** to fire at the nearest hostile inside weapon range;
- raiders pick the closest target, so NPC traders, miners and patrols can be attacked and
  destroyed instead of the player always drawing every shot;
- shields absorb damage first and recharge after four seconds out of fire;
- kills pay a credit bounty and count toward bounty contracts and war progress, but not
  toward the "earn credits from sales" objective;
- destroyed raiders drop cargo scaled to hull size: small ships drop a few basic materials,
  medium ships drop refined components, and large wrecks drop multiple high-value components;
- **starter and core systems** use a calmer ambient cadence: a new game starts with **no
  raiders on the field**; Sol's first ambient spawn arrives after roughly 90–150 seconds with a
  cap of three, while other core systems use a 60–100 second cadence with a cap of five.
  Frontier systems keep the higher 90–180 second cadence and cap of six. War fronts still add
  pressure, but at a slower 35–60 second cadence;
- every accepted **bounty/clearance contract** creates a deterministic pirate POI in the
  target system and spawns a dedicated raider pack around it; the site and pack are marked
  on the minimap, and those kills count toward the contract;
- firing your weapon or taking hostile fire starts a **combat lock** that lasts ten seconds
  after the last shot; while locked, stations refuse docking, the mining view stays closed and
  the HUD shows the remaining combat time, so you cannot escape a fight by docking mid-battle.
  Destroying the last hostile in the system clears the lock immediately;
- hull breaches still return you to dock and cost your cargo.

Combat modules and officers raise damage, range, fire rate and shield capacity. Escorts
commissioned in the Fleet tab fly with you and engage raiders independently.

### Storylines

The campaign is now a four-arc storyline layer over the same sandbox. Open the station
**Story** tab to see every chapter, accept its operation, make decisions and read recovered
lore. Story operations appear on the **Storyline** contract sub-tab and do not consume normal
contract slots.

- **First Light (introduction)** — the opening campaign. It introduces the recurring cast,
  walks the player through flight, mining, docking, refining, market, scanning and combat,
  and establishes the frontier's three powers before any long arc begins. Five chapters:
  first ore, first steel, first anomaly, first kills, then a compass choice that sets faction
  standing and completes the introduction.
- **The Quiet Signal** — scan anomalies to recover a repeating pre-collapse tone, triangulate
  five signal nodes across Sol, Proxima, Vega, Tau Ceti and the Outer Rim, then cross into the
  **Silent Reach**. Three story-gated systems (Silent Verge, Silent Nave and Silent Core) only
  unlock after the lattice is resolved. Signal nodes appear as violet echoes on the minimap
  and Star Map; Caretaker wardens, echo drones and signal wraiths guard the lattice. The
  ending can silence, broadcast or sell the archive.
- **The Cinder War** — a false flag at the Proxima fold opens four **war fronts** with their
  own intensity, controller, risk, spawn pressure, blockade level and price modifiers. War
  fronts use Cinder corvettes, Concord sentinels, saboteur drones and other data-driven enemy
  archetypes. War kills count toward the arc, and the final accord can back Concord, arm the
  Freeholders, hand the lanes to the Syndicate or force a ceasefire.
- **The Freeholder Ledger** — every station now tracks prosperity, morale, charter and four
  needs (food, water, medicine and fuel). Needs rise over time, raise local prices, trigger
  shortages and can be relieved from the Story tab by delivering supplies from cargo or
  storage. The arc follows a missing auditor's ledger, the manufactured shortage, and a final
  station charter decision that changes station ownership across the run.

First Light is available from the start and the three long arcs stay locked until it is
completed. Finishing the closing compass choice unlocks the Quiet Signal, the Cinder War and
the Freeholder Ledger together; each arc then paces itself through its own chapters and
decisions.

All four arcs share one state model saved with the run: chapter progress, flags, choices,
signal sites, war fronts, station needs and codex entries. New enemy archetypes, items,
systems, story chapters and codex entries are loaded from data files, so mods can add to the
same systems without new hard-coded branches.

### Character dialogue

The storyline now speaks through a recurring cast rather than mission text alone. A new
**COMMS** panel appears above the game and station windows with a speaker portrait, a
context scene image, the speaker's name and role, and one transmission at a time. Use
**CONTINUE** to advance; the intro can be skipped.

- A **seven-part intro sequence** plays once on a fresh run, introducing Archivist Ilo,
  Rine Okada, Toma Reyes, Director Vey, Mara Venn and Sable Voss before the first ore is cut.
- Accepting a **story operation** plays a chapter briefing from the relevant character.
- Completing a **story chapter**, **objective**, **campaign step** or **standard contract**
  triggers a character response.
- Docking at a station periodically starts a new **docked transmission**, with a cooldown,
  one-time lines and flag-gated war/ledger/Silent Reach variants.
- Story **endings** play epilogue lines from the characters affected by the choice.
- The station **Story** page lists every contact with their role and short bio, and the codex
  stores the recovered lore. Seen dialogue and docked-prompt cooldowns are part of the save.
- Eight original pilot portraits live in `assets/portraits/`, and eight context scenes
  (Vesta Station, the Kestrel survey tug, the refinery floor, Concord patrol, the ledger fire,
  a pirate wreck, the docking ring and the Silent Reach) live in `assets/scenes/`. Both are
  data-driven: characters point to a portrait and dialogue lines can point to a scene.

### Outfitting

`data/modules.json` defines 33 modules across weapon, shield, engine and utility slots.
Buying a module fits it immediately; removing one stores it for free refitting. Effects are
live: cargo pods, mining arrays, drive tuners, fuel scoops, targeting cores, salvage rigs and
two shield tiers.

Weapon modules come in four classes, each with **S/M/L/XL** mounts whose damage, range and
cost scale with the hull class: **guns** (fast kinetic fire), **missiles** (long-range
projectiles and multi-shot salvos), **plasma** (slow heavy bolts with splash) and **drones**
(autonomous combat drones, plus utility-slot mining drones that speed extraction). The
outfitting page has a **PREVIEW** button: selecting any module shows its before/after stats
with green benefits and red drawbacks before you commit. Outfitting is grouped under the
**Shipyard** category alongside hull upgrades and the fleet.

Permanent station-wide upgrades are **grid-placed factory modules** on the Factory Floor:
Auto-Refinery (faster builds), Storage Bay, Ore Sorter (larger platform deliveries), Defense
Grid (lower contraband scan risk), Trade Uplink (better sale prices) and Repair Dock
(half-price hull repair). There is no separate station-module menu.

### Factory floor, conveyors, power and base defense

Every station and outpost has a **Factory Floor** tab with an expandable top-down grid, inspired
by Factorio and The Crust. Player-owned outposts are editable: select a tool in the build palette
and click a cell to place it; right-click or the **Dismantle** tool removes a module for a 50%
credit refund. Communal hubs show the same view with a **read-only NPC example floor** and no
build, expansion, repair or upgrade controls.

- **Physical item flow** — every processing building has its own input and output buffer.
  Ore Inputs pull mined ore and chemicals from station storage into their output buffer;
  conveyors carry actual cargo between buildings with visible moving cargo dots and direction
  chevrons. Click a conveyor again with the Conveyor tool to rotate it.
- **Per-machine recipes** — auto mode picks the first available unlocked recipe for that
  machine. Use the **Configure Machine** tool, then click a refinery or fabricator, to force a
  specific recipe from a dropdown. Manual recipes stay selected until changed.
- **Power** — Fusion Generators produce 30 power each. Refineries, fabricators, ports, turrets
  and shields draw power. If demand exceeds supply, every processor slows or stops and base
  defense is scaled down; the tab reports `POWER SHORTAGE`.
- **Outputs** — **Storage Output** returns goods to station storage, **Market Export** sells
  what reaches it, and **Freight Export** ships cargo to another discovered system. Each shipped
  batch spawns a visible freighter run.
- **Raids** — working factories periodically attract raids. Defense is compared to raid
  strength; powered turrets and shields can repel the attack, while undefended floors take
  damage. Damaged modules stop working until repaired for credits.
- **Expansion** — spend credits and stored steel/glass to grow the floor from 16 x 9 up to
  28 x 16, adding more build space and production lines.
- **Storage and defenses** — Storage Racks add 120 station capacity. Turrets and Defense Shields
  add base defense; powered defenses fire on raiders that approach the station and reduce
  customs scan risk.

Factory layouts, per-building buffers, belt cargo, machine recipes, damage, raid state,
expansion size, progress and lifetime output are saved per system. The floor keeps running
while you are docked or flying elsewhere.

### Visible logistics traffic

Player logistics are now visible in the system. Each active hauler in the current system spawns
a looping top-down freighter carrying a cargo tag, and online mining platforms generate ore
barge traffic. Factory **Freight Export** shipments launch one-shot freighters toward the target
system. Logistics ships appear on the radar as small green rectangles.

### 3D isometric factory view

The Factory Floor defaults to a **3D orthographic isometric view** built in Godot 3D from
procedural meshes: floor grid, modular processing blocks, generator cores, turret barrels,
damage warnings, belt direction and animated cargo spheres. Mouse wheel zooms, middle-drag
orbits, left-click places and right-click dismantles. The **2D GRID / 3D ISO** toggle switches
views at any time, and the high-contrast **BACK TO STATION** button in the top-right returns to the
station overview without hunting through the tab rail. Both views read and write the same factory
state.

### Planetary colonies, fleet orders and jump routes

- **Planetary colonies** - open **Star Map -> Local System** and inspect a planet. Claimable
  systems can host one surface colony per planet. Founding and upgrading costs credits plus
  steel, hull plates and circuits. A colony extracts a deterministic ore from the system,
  ships it into station storage or the factory delivery point every 45 seconds, and reaches
  up to three tiers. Colonies keep producing while you are docked or elsewhere and are saved.
- **Fleet formations and orders** - the **Fleet** tab cycles the escort wing through wedge,
  line, echelon and box formations. The standing order sets their behaviour: **screen** stays
  close, **attack** hunts hostiles at long range, and **hold** fires in place without chasing.
- **Jump routes** - in the galaxy Star Map, add discovered systems to a jump route and clear
  it from the same rail. The route is saved. With an Autopilot Core fitted and autopilot
  engaged, the ship homes on the local jump portal and folds through each waypoint
  automatically; a completed route clears itself.

### Upkeep, blockades and shortage contracts

- Officers, escorts, haulers, outposts, factory modules and anchored platforms charge
  **operating upkeep** every minute. Unpaid cycles reduce factory efficiency until the bill is paid.
- **Faction blockades** are system events that raise prices and add jump risk. Arriving during
  a blockade can trigger a pirate ambush.
- High local demand periodically posts **shortage contracts** on the contract board: deliver
  the scarce good back to the system for a premium. Dynamic offers pay credits and reputation,
  but not unlimited skill points; they are saved and pruned when completed or failed.

### Save schema and service boundary

Saves now carry a schema `version` and pass through `scripts/services/save_service.gd` before
loading, giving future content updates a single migration point. The 3D views, save migrations
and simulation remain separated from presentation code so either view can evolve independently.

### Blueprint research

Anomalies, campaign steps and the Research tab's **Fund Research** button award research
points. Blueprints in `data/blueprints.json` form a ten-node tech tree and cost both research
points and credits, so the late-game tree competes with ship and factory spending. They unlock
skill-gated recipes (stainless steel, batteries, advanced circuits, ion drives, superalloy
billets, automated miners and station cores), modules and the Sovereign flagship, which now
sits behind the superalloy program.

### Tiered industry chain

Refining and fabrication now form four explicit tiers, and every recipe row shows its tier:

- **Tier 0** — coke, iron, copper, alumina, aluminium, steel, glass, water and methane,
  plus the first refined components: copper wire, ceramic insulators and carbon composite.
- **Tier 1** — metallurgy unlocks rolled steel plate, aluminium sheet and magnet cores;
  chemistry unlocks optical lenses and water electrolysis; stainless steel, circuits, hull
  plates, thrusters, sensor arrays, cargo pods and outpost kits sit at this tier.
- **Tier 2** — metallurgy unlocks titanium sheet, superconductors and shield emitters;
  chemistry unlocks electrolyte and batteries; precision fabrication unlocks photonic
  wafers, advanced circuits and mining drones.
- **Tier 3** — fuel chemistry unlocks fuel cells and reactor cores; exotic metallurgy unlocks
  superalloy billets and iridium alloy; mining and navigation skills unlock automated miners
  and jump cores; station cores combine the full reactor/shield/hull spine. The Sovereign
  blueprint now requires the superalloy research chain.

Research is an alternative path, not a free skip: `unlocks_recipe` blueprints bypass the
matching skill gate, while an optional `requires_blueprint` field is a hard research gate.
The ten-blueprint tree now runs stainless → batteries → advanced circuits →
superalloys/automation → ion drives/station cores → Sovereign.

### Exploration, anomalies and salvage

New galaxies combine the hand-authored core systems with 14 generated systems spread across tiers
0-8, so tier 0 and tier 1 each contain several charted systems rather than a single entry. The
higher-tier generated systems remain the frontier; lower-tier generated systems are marked core,
use safe traffic settings and require the same jump skills as their hand-authored neighbours.

Every system spawns three to six hidden **anomalies**: derelict freighters, unstable wrecks,
xenoliths, ghost beacons and hulk clusters. Their type and position are randomised per galaxy
seed, so an unstable wreck is not always in the same place in every run, while staying stable
within a save. At least one wreck or derelict is guaranteed, and sites alternate between a
nearer search band and the deep band. Anomalies stay off the minimap until the ship is within
scanner range; once noticed, an off-screen site gets a gold screen-edge arrow with its name
and distance. Fly close and press **R** to salvage. Each site has deterministic loot, credit
and research payouts and a possible hull hazard, and is marked resolved permanently in the save.
Each anomaly type renders a matching procedural model: broken freighter and warship hulls,
clustered hulk wrecks, a solar-panelled research cache, a dish beacon, a fold ring or crystal
shards.

Each planet also seeds a one-shot **Research Cache** in nearby orbit, positioned randomly per
galaxy seed; scanning it pays research and a little salvage. Rare systems additionally hide a
**Micro-Jump Rift**. Scanning the rift folds you into a deep-space pocket with a pirate pack;
clearing it awards rare tech/components, credits and research, then returns you to the rift
site. Both special sites use the same scan-and-resolve flow as other anomalies.

Systems at tier 2 and above also spawn a fixed, deterministic set of risk-banded exploration
sites: **wreck fields**, **rich ore caches** and **abandoned stations**. Deeper sites follow
the same scan-and-resolve flow, scale credits, loot amounts and research by depth (1.0x, 1.4x,
1.8x, up to 1.6x for the deepest band) and appear on the local System Map once the system is
mapped. Exploration sites are visible in the Agency tab with scanned/unresolved state.

### NPC corporations and crews

A player can found one NPC corporation for 500 cr from the station **Corporation** tab and
upgrade it twice (1600 cr then 3600 cr). Level controls crew capacity (6 / 9 / 12) and fighter
wing cap (3 / 4 / 5). Each station offers three rotating applicants with portrait, fighter or
miner role, level, combat style (gunner/missileer/plasma/drone handler), personality and a
salary ask with a hidden minimum floor. **HIRE** pays the ask; **OFFER** makes a counter-offer
that can be rejected if it falls below the floor.

Hired fighter pilots fly as visible escorts using the assigned hull's size model and stats,
gain XP for hits and kills, retreat to the hub when badly damaged, and can be cycled to escort a
specific mining pilot instead of the player's wing. Mining pilots run independent 15-minute
cycles in their current system, visibly fly to a belt site, deliver ore to that system's
station storage and gain XP. Crew morale slowly rises when paid and falls while upkeep is
unpaid; low morale produces a pay demand with a countdown, and ignoring it makes the pilot
leave. Pilots can be dismissed to return an assigned hull to the spare hangar pool. Assigning a
spare hull removes it from the hangar; losing a pilot in battle or to a pirate mining ambush
loses that assigned hull permanently. Miner ambushes spawn a visible pirate pack at the miner's
location, and escorts assigned to that miner defend it automatically.

In multiplayer, corporation roster and applicant data is local per player, like other personal
piloting state; pirate outposts, territory taxes and the galaxy layout are shared from the
host seed and remain save-safe.

### NPC mining outposts

After the **First Light** campaign step, tier-0 systems offer a construction project at their
large asteroids. Fly within range of a large asteroid and press **E** to found the NPC mining
outpost. The project then asks for **5–10 deliveries** of tier-0 ore, refined goods or food;
each request names an item and amount, and **E** at the site hands it over for credits. The
star map's right rail shows the selected system's project status and current request.

Finishing the deliveries builds a permanent **NPC Mining Outpost** station at that asteroid.
The outpost restocks ore, food and medicine across nearby stations, softens local ore and
refined-goods prices, and continues producing ore into the local market over time.

### Narrative campaign

`data/campaign.json` runs an eight-step story chain in the mission log: prove the claim, found
an outpost, finish contracts, survey systems, fight raiders, build factory modules, recover
anomaly cores and finally reach the Outer Rim. Each step pays credits, research and skill
points.

### Price history, trade planning and smuggling

The economy records a rolling sell-price history for every discovered system and commodity
(every 20 seconds and after each player trade). The Trade tab ranks live arbitrage routes and
shows recent price direction.

Contraband (**narcotics**, **arms caches**) can be bought and sold in the Market's Black Market.
Each transaction raises local **heat**. Jumping into a system with contraband can trigger a
customs scan; failure confiscates the goods and levies a fine. Defense Grid modules reduce the
chance. Heat decays over time.

### Updates

The game checks the public GitHub releases feed on startup and from **CHECK FOR UPDATES**
in the main and pause menus. When a newer version is available it shows the release notes
and can download the matching artifact. Windows and Linux verify the downloaded binary
against the release `SHA256SUMS.txt`, then a helper waits for the game to exit, replaces the
executable and relaunches it. Android opens the APK download for the system package
installer; iOS opens the release page because apps cannot self-install outside the App
Store. Editor builds open the release page instead of replacing the Godot executable.

### Audio, controller and localisation

On desktop, FMOD runs a 21-event bank set authored under `audio/fmod` and mapped through the
semantic audio service (weapons, combat impacts, engine/mining/ambience loops, UI, music
crossfades and a `WarpSpool` jump charge-up event), with positional playback for world sounds.
The startup FMOD splash and pause-menu credits satisfy the licence attribution. The original
procedural audio autoload remains the fallback when FMOD or its banks are unavailable; it
synthesises UI, laser, hit, jump, warp and alarm tones without binary assets and generates the
ambient score live (skipped under the headless server). Movement, mining, docking, scanning,
deploying and firing all have keyboard and gamepad bindings. `data/locale.json` ships English
and Spanish strings for HUD labels, station tabs and section headers, with `Loc.t(key, fallback)`
providing English fallback.


---
[Back to README](../README.md)
