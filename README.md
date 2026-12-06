# OREBOUND — 0.3alpha7

A top-down 2D space mining and factory game, built in **Godot 4 + GDScript**.

You fly a survey vessel between faction-owned star systems, cut ore out of asteroids, dock
at stations, and refine that ore into materials using **real industrial chemistry** —
blast-furnace iron, basic-oxygen steel, the Bayer and Hall–Héroult aluminium processes, the
Kroll process for titanium, Czochralski silicon wafers, and more. Refined materials become
components, components become ships, **Outpost Kits** and **Mining Platforms**, and those
let you found a frontier factory station or anchor automated extraction rigs on huge static
asteroids.

The project now includes a player-driven economy, three NPC trading factions with independent
miners/traders/fabricators, random system events, timed refining and fabrication with live
progress bars, large static asteroids with remote mining platforms, a skill tree, shipyard,
station storage, timed contracts, recipe tracking, batch crafting, volatile asteroids and
persistent depletion and traffic-scaled asteroid recovery. A combat pass adds pirate raiders, shields, weapons, bounty contracts,
escorts and officers; a fitting pass adds module slots and factory upgrades. A hull overhaul splits ships into
general, combat, hauling and mining classes across S/M/L/XL sizes, with purchased licenses, component construction,
size-gated refits and capability-scaled pirate packs. Blueprint research,
scan-and-salvage anomalies, an eight-step narrative campaign, a five-chapter First Light
introduction plus three interlocking storylines with branching endings, price history and a trade planner,
smuggling with customs enforcement, a player logistics fleet, a limit-order exchange, hull
insurance, multiplayer sector chat, procedural audio, full keyboard and gamepad menu/grid
navigation, and English/Spanish localisation hooks round out the slice.
Stations and outposts have a physical top-down factory floor: generators, refineries,
fabricators, directional conveyors carrying visible cargo, input/output ports, storage and
defenses on an expandable grid, with per-building buffers, power and base-defense networks.
Factories can be raided and damaged, and visible haulers and freighters move through the system.
Systems are scaled up with named asteroid belts; Sol is communal, while outlying and
seed-generated deep-space systems sell asteroid claims and allow one player-owned factory each.
Player ships and stations use layered procedural top-down models inspired by industrial sci-fi
concept art. The station interface is a draggable, resizable window, and notifications render
in an always-on-top bar even while docked. A direct host/client multiplayer scaffold supports
up to eight players, invite codes, co-op/versus modes, and a headless dedicated server with an
admin console and file logging, while a data-only mod loader lets players add items, recipes,
systems and other content.

![space](docs/preview_space.png)
![mining](docs/preview_mining.png)
![menu](docs/preview_menu.png)
![intro](docs/preview_intro.png)
![story](docs/preview_story.png)
![pause](docs/preview_pause.png)
![starmap](docs/preview_starmap.png)
![station](docs/preview_station.png)
![fabricate](docs/preview_fabricate.png)
![contracts](docs/preview_contracts.png)
![cargo](docs/preview_cargo.png)
![npc offer](docs/preview_npc_offer.png)
![market orders](docs/preview_market_orders.png)
![npc factory](docs/preview_npc_factory.png)
![factory](docs/preview_factory.png)
![shipyard](docs/preview_shipyard.png)
![upgrades](docs/preview_upgrades.png)
![fleet](docs/preview_fleet.png)

---

## Play it

Godot 4 is already installed on this machine. From the project folder:

```powershell
.\play.bat
```

`play.bat` finds the Godot executable automatically. To run it directly instead:

```powershell
godot --path .          # if Godot is on your PATH
```

To open it in the Godot editor:

```powershell
.\play.ps1 --editor
```

### Controls

| Key | Action |
| --- | --- |
| `W` / `S` | thrust / retro-brake |
| `A` / `D` | rotate |
| `E` | open the mining view for a nearby asteroid |
| `R` | scan an asteroid’s ore patches, or scan / salvage a signal, anomaly or cargo canister |
| `Space` | fire ship weapons at the nearest hostile in range |
| `F` | dock at a station (when inside its ring) |
| `B` | deploy an outpost kit at the survey beacon, or anchor a mining platform on a large static asteroid |
| `F5` / `F9` | save / load |
| `Esc` | toggle the in-game menu in flight, or leave the station menu |
| `Ctrl` / `Shift` + build | repeat a recipe until inputs, skill or cargo space run out |
| Factory Floor click / right-click | place the selected module / dismantle a module; click a conveyor again to rotate it |
| `Q` / `E` or gamepad LB / RB | previous / next station tab |
| `R` or gamepad X on the factory grid | rotate the conveyor under the cursor |
| `P` | toggle autopilot toward the current mining target (needs Autopilot Core) |
| `T` | open sector chat (multiplayer) |
| `Esc` | close chat input, or leave the station menu |
| 3D factory wheel / middle-drag | zoom / orbit the isometric factory view |
| gamepad D-pad + A | move the factory cursor and place the selected module |
| drag header / corner grip | move / resize station window height |
| **Gamepad** | left stick turns, right trigger thrusts, A thrust, B brake, X mine, Y dock, LB scan, RB fire, Back deploy |
| **Touch** | left thumb analog stick (thrust/brake/turn); right thumb FIRE, MINE, SCAN, DOCK, AUTO; top-centre pause |
| `F10` (debug build) | open the developer context menu |

Mining fills your cargo hold. Sell raw ore for a little, or refine it first for a lot.
Fuel is consumed while thrusting and can be bought at any station market. Flying into the
star’s solar-collection zone regenerates fuel, but the inner corona damages the hull. If the
tank empties, an emergency ion drive keeps the ship moving at **10% of its normal top speed**
so you can limp back to a station or the star. Hull damage from coronas and volatile bursts can
be repaired at a station.

### Mobile (Android & iOS)

Orebound is landscape-first on phones and tablets. Desktop uses a 1600×900
design surface; handhelds switch to a **1280×720 logical surface**, the mobile
baseline recommended by the Godot guidelines, so text and touch targets are
substantially larger on 1080p+ phones and tablets. The project keeps the GL
Compatibility renderer and `canvas_items` keep-height stretching, so wider
phones reveal more of the sector instead of adding side bars. The HUD, station
window and touch overlay respect `DisplayServer.get_display_safe_area()` for
notches, punch-holes and rounded corners.

- **Touch controls**: a safe-area-aware analog movement stick on the left
  (vertical = thrust/brake, horizontal = turn) and large right-thumb buttons for
  FIRE, MINE, SCAN, DOCK and AUTO, plus a top-centre pause button. The stick is
  handled directly in `_input` with explicit finger tracking; the action buttons
  are real Godot `TouchScreenButton` nodes. Multi-touch is native: hold FIRE with
  one thumb while steering with the other, or push diagonally to thrust and turn
  at once. Hit areas are 8% larger than the drawn circles. Press MINE near a rock
  to open the Mining View, then tap a patch to aim and fire; use the on-screen
  SCAN/LEAVE buttons. The overlay is automatic on Android/iOS and can be forced
  with `.\play.ps1 --autostart -Touch` or the Station → Skills → Accessibility
  **TOUCH CONTROLS** setting.
- **Mobile layout**: phones get a compact flight card (ship, credits and four
  bars), a collapsible mission log in the top-right, and the minimap below it in
  the same corner. The stick and action cluster own the bottom corners; the
  keyboard prompt, help panel and news ticker are hidden while touch controls are
  active. Toasts become bottom snackbars when docked and mid-lower banners in
  flight, so they no longer cover the top status or station header. When docked
  the station uses the full safe-area width and the persistent mission log is
  hidden.
- **Lifecycle**: Android back closes the station, advances dialogue, closes the
  pause menu or opens the pause menu; Android/iOS pause or focus loss triggers an
  autosave. Mobile builds cap at 60 FPS to reduce heat and battery drain.
- **Export presets** are checked in for **Android** (`com.orebound.game`,
  arm64-v8a + armeabi-v7a, APK by default) and **iOS** (bundle ID placeholder,
  team ID to fill in). See [docs/MOBILE.md](docs/MOBILE.md) for the Android
  Studio/JDK 17/SDK 35/NDK steps, keystore and AAB guidance, and the macOS/Xcode
  iOS workflow.
- `.\build_mobile.ps1 -Target android` builds an APK; `-Target ios` must run on
  macOS. The current release artifacts live in `builds/release/`:
  Windows `.exe`, Linux `.x86_64`, Android `.apk`, and an iOS Xcode project
  `.zip` that needs Xcode signing on macOS to produce the final `.ipa`.

### 0.3alpha7 crash reporting and in-game bug reports

Orebound can now capture crashes and file bug reports without leaving the game:

- **Automatic crash capture** — an unclean shutdown is detected on the next launch,
  the last heartbeat and debug-log tail are packed into a `[Crash]` GitHub issue,
  and duplicate sessions are deduplicated.
- **REPORT A BUG** on the title screen and in the pause menu — the dialog captures
  the current viewport, attaches a screenshot, tech info and the last 240 debug-log
  lines, and files a `[Bug]` issue.
- **Local queue first** — reports are written to `user://reports/pending/` before any
  network call and retried later.
- **Optional production reporting** — automatic crash upload defaults on for
  alpha/beta/rc builds and off for production. Options exposes **AUTO CRASH
  REPORTS** and **REPORT LOGS** on both menus.
- **Pluggable transport** — `OREBOUND_REPORT_ENDPOINT` for a relay (recommended for
  distributed builds), `OREBOUND_GITHUB_TOKEN` for direct GitHub REST uploads, or an
  authenticated `gh` CLI. With no transport the report stays queued and the dialog
  offers a prefilled GitHub issue URL.
- **Screenshots** are uploaded to a `crash-reports` branch when GitHub auth is
  available and referenced inline in the issue body.

**Self-critique:** automatic crash reporting is on by default for prerelease builds,
which is useful while the game is unstable but does mean an alpha tester can file a
crash without opting in. Production defaults to off and the toggle is visible in
Options. The no-token path intentionally degrades to a local queue plus a prefilled
browser URL rather than embedding a GitHub credential in the binary.

### 0.3alpha6 hull classes, licenses and momentum combat

The shipyard is now a full hull-class progression instead of five fixed hulls:

- **Four roles** — general, combat, hauling and mining — each with **S, M, L and
  XL** hulls, for 16 data-driven hulls in `data/ships.json`.
- **Hull licenses** in `data/hull_licenses.json` gate purchase, selection and
  construction. Licenses are bought once, persist in saves, and require the
  matching pilot, command, logistics or mining skill.
- **Purchase or build** — licensed hulls can be bought with credits or built
  from fabricated components using per-hull `build_components` and
  `build_credits`.
- **Per-hull mounts** — weapon, shield, engine and utility capacity comes from
  each hull's `mounts` array, and module sizes are gated (an S hull cannot fit an
  M module). Switching hulls returns incompatible modules to storage.
- **Class bonuses** apply only to that hull's role, so combat hulls get weapon
  and accuracy bonuses while haulers get cargo and fuel efficiency.
- **Size-tiered refits** — upgrade lines are rated S/M/L/XL in
  `data/hull_upgrades.json`; S refits appear on S hulls, XL refits on XL hulls,
  with larger bonuses and costs at each size.
- **System availability** — core systems sell S/M hulls, while frontier systems
  sell L/XL hulls.
- **Capability-scaled piracy** — ambient spawn caps, double-spawn chance and
  pirate hull sizes scale with the player's current hull power, so capital ships
  draw L/XL packs instead of lone S raiders.
- **Momentum targeting** — every shot rolls against range and target speed.
  Fast, small targets are harder to hit, and long-range hits land with reduced
  impact. Misses draw a drifting shot and a `MISS` marker instead of silent
  instant damage.

**Self-critique:** hull progression is deliberately gated twice — license plus
skill/credits — so a new pilot cannot skip straight to a capital ship. The trade
off is that the shipyard shows locked hulls instead of hiding them, which keeps
the long-term goal visible but makes the catalog busier. Upgrade lines are
size-specific and do not transfer across hull sizes; that is intentional, but
players who downgrade will see their old refit bonuses stop applying.

### 0.3alpha5 mining beam feedback

The Mining View now gives the mining action visible feedback instead of a thin
static aiming line:

- a dedicated bottom-right **MINE** button with a hold state, pulsing ring and
  `BEAM ACTIVE` label;
- a layered beam (outer glow, mid beam, white core) with a muzzle bloom;
- a bright impact flare, rotating sparks and a short extraction pulse ring when
  ore is actually removed;
- the targeted ore patch highlights while the beam is on it;
- the button, mouse, touch and keyboard mining paths all share the same press
  transition, so the effect is visible immediately even during the 0.22s
  entry-guard window.

On touch, hold MINE with one thumb and aim with the other; touching the asteroid
still fires directly. `docs/preview_mining.png` is updated with a firing capture.

**Self-critique:** the beam effect is deliberately short and local rather than a
screen-wide flash, so it does not obscure the patch list or volatile-pressure
bar. The MINE button duplicates the existing touch-anywhere start, but gives
players a stable hold target while aiming with a second finger.

### 0.3alpha4 pirate spawn rebalance

The starter and core systems were spawning raiders too aggressively for early
progression: Sol opened with two or three hostiles, then added another every
25–55 seconds up to eight, with a 40% chance of a double spawn. That made mining,
refining and the opening story steps a race against constant combat.

Spawn pressure is now data-driven in `data/balance.json` under `spawns`:

| Area | Initial cap | Ambient cadence | Active cap | Double chance |
| --- | ---: | ---: | ---: | ---: |
| Starter (Sol) | 1 | 90–150s | 3 | 0% |
| Other core systems | 3 | 60–100s | 5 | 20% |
| Frontier systems | 4 | 90–180s | 6 | 0% |
| War fronts | — | 35–60s | +3 over cap | — |

Sol also carries a `starter: true` flag in `data/systems.json`. The opening
combat chapter still has raiders, but they arrive at a pace that leaves room to
mine, refine and read the story. Bounty/clearance contracts remain a way to get
a dedicated fight immediately.

**Self-critique:** the starter cadence is deliberately conservative; a player who
rushes straight to the “destroy two raiders” step may wait a couple of minutes
or take a bounty contract. The alternative — keeping a fast cadence and only
reducing the cap — still produced constant interruptions. Frontier and war
pressure is unchanged or only slightly softened so the dangerous systems still
feel dangerous. No economy, progression or combat-stat balance changed. See
[docs/rebalance_0.3alpha4.md](docs/rebalance_0.3alpha4.md) for the full rationale.

### 0.3alpha3 global menu pause

The in-game **MAIN MENU** now performs a true global pause. Pressing `Esc` or the
station header **MENU** button freezes the world and the autoload simulation:
crafting, platform production, economy/event ticks, contracts, upkeep, asteroid
respawn, cargo transfers, NPC offers, trade orders and story timers. The pause
menu itself keeps running so Save/Load/Options/Resume still work. Closing the
menu restores the previous state: flight resumes, or the station remains paused.

The title screen also suppresses simulation ticks until **New Game** or
**Continue** starts a run. The menu text and README no longer claim that flight
continues while the menu is open.

### 0.3alpha2 dialogue focus hotfix

Closing the last transmission while docked now releases the dialogue modal
completely. The 0.3alpha dim backdrop was hidden by the panel-finished signal but
the full-screen `ColorRect` stayed visible with `MOUSE_FILTER_STOP`, so touch and
mouse clicks never reached the station. The hotfix:

- hides the dim backdrop whenever the active/queued dialogue becomes empty;
- releases focus from the hidden CONTINUE/SKIP buttons so keyboard and gamepad
  navigation is not trapped;
- returns keyboard/gamepad focus to the active station tab when the station is
  open;
- adds selftests that require the modal backdrop to disappear on close and that
  the mobile mission log still expands/collapses correctly.

This affects Android, iOS and desktop alike.

### 0.3alpha mobile UI pass

The 0.3alpha release is a small-screen readability pass. The first mobile
screenshots showed too much chrome: a full-width status card, a permanent
mission log, a minimap floating in the play area, toasts over the station header
and a station window designed for a desktop mouse.

- **Flight HUD** — the status card is now compact (ship, credits, hull, shield,
  cargo, fuel; property/heat/event prose removed). The mission log collapses to
  its header and expands on demand. The minimap moved to the top-right corner,
  below the collapsed log, clear of the flight path and thumb controls.
- **Popups** — toasts are bottom snackbars when docked and mid-lower banners in
  flight; the NPC hail sits in the lower-middle of the screen with larger
  ACCEPT/DECLINE buttons. Dialogue hides the flight chrome and adds a dim
  backdrop, so transmissions read as a modal instead of covering the top info.
- **Station UI** — the station is a full-safe-area window on phones/tablets with
  a larger title, credits and 44px navigation/action buttons. Page subtitles and
  desktop-only footer instructions are hidden. Recipe cards promote the produced
  item to a bright `OUTPUT → …` line, hide the CRAFT INPUTS link clutter, and use
  larger BUILD/ALL/TRACK controls. Market rows simplify price text and enlarge
  BUY buttons; contract cards drop the long description on small screens.
- **Review against mobile patterns** — persistent information is reduced to the
  top corners, primary actions live in the bottom corners, the map sits in a
  corner rather than the play field, and modal content dims the background. This
  follows the same hierarchy used by map/trading apps: compact status, one
  collapsible secondary panel, large thumb-reachable actions.

**Self-critique:** the station still uses a 16-page vertical rail on phones; it
scrolls and the buttons are now finger-sized, but a bottom category bar plus a
page segmented control would be the next step. The fixed analog stick base is
also still less adaptable than a floating stick. No economy, combat or
progression balance changed in 0.3alpha.

### 0.2alpha touch controls

The 0.2alpha release is an input-focused pass. The previous mobile overlay used
child `Control` touch zones and translated GUI input into InputMap actions; it
passed direct-handler tests but failed on real phones and tablets. A digital
four-way pad was then tried, but a d-pad does not translate the desktop
forward-thrust / left-right-rotate scheme well: the player either needs two
fingers to thrust and steer or has to tap-turn repeatedly. The final overlay uses
an analog stick for movement and native `TouchScreenButton` nodes for actions.

- **Analog movement stick** — vertical axis is thrust/brake and horizontal axis is
  turn, mirroring `W`/`S` + `A`/`D`. Push diagonally to thrust and turn at once.
  A single thumb therefore flies the ship without chorded d-pad presses. Turn
  uses the analog strength with a 16% dead-zone; thrust/brake engage past 28%.
- **Direct input path** — the stick is read in `_input` with an explicit finger
  index, not through `Control.gui_input`. This avoids the 0.1alpha routing
  failure and keeps the stick working even when a finger leaves the drawn base.
- **Native action buttons** — FIRE, MINE, SCAN, DOCK, AUTO and pause are
  `TouchScreenButton` nodes, which track multiple fingers and drive InputMap
  actions directly. Hit areas are 8% larger than the drawn circles.
- **Safe layout** — the stick base and action cluster sit inside the display safe
  area; AUTO is clear of the mission-log gutter and the news ticker is hidden
  while touch controls are visible.
- **Focus-loss safety** — held stick actions and buttons are released through
  `NOTIFICATION_PAUSED`, preventing a stuck thruster or FIRE after a phone call
  or app switch.
- **Real input tests** — the selftest pushes `InputEventScreenTouch` and
  `InputEventScreenDrag` through the viewport and requires the stick to thrust,
  turn, brake, release, and coexist with a held FIRE button.

**Self-critique:** the analog stick is the right translation of the tank-style
desktop controls, but a fixed base is less adaptable to very small hands than a
floating stick. The action cluster is still dense on a 5-inch phone. The next
mobile pass should add user-adjustable button scale/opacity and an optional
floating-stick mode after real-device feedback. No economy, combat or progression
balance changed in 0.2alpha; the 0.1alpha balance pass below remains in force.

### 0.1alpha balance pass

The first alpha balance pass is data-driven through `data/balance.json`:
starting credits, contract reward/time, ship/module/upgrade/factory costs,
upkeep, bounty/salvage, enemy HP/damage, asteroid patch richness and volatile
heat. The rationale and self-critique are in
[docs/rebalance_0.1alpha.md](docs/rebalance_0.1alpha.md).

### Station tabs

| Tab | What it does |
| --- | --- |
| **Refine** | Tiered metallurgy / chemistry chains: coke, iron, steel, aluminium, titanium, silicon, glass, water and methane, plus component refining into copper wire, ceramic insulators, carbon composite, rolled plate, aluminium sheet, magnet cores, optical lenses, titanium sheet, electrolyte, photonic wafers and superalloy billets. Every job is timed by recipe difficulty, with a live progress bar. Ready recipes sort to the top, and cargo plus station storage both count as inputs. Use **ALL** or Ctrl-click to batch. |
| **Fabricate** | Tier 0–3 fabrication consuming the refined components: wafers, circuits, hull plates, thrusters, batteries, superconductors, fuel cells, advanced circuits, sensor arrays, cargo pods, mining drones, shield emitters, reactor cores, automated miners, jump cores, station cores, ion drives, outpost kits and mining platforms. Timed builds, ready recipes first; **TRACK** pins a fabrication recipe's requirements to the flight HUD. |
| **Market** | Buy and sell local goods. Prices react to your trades, NPC faction traffic and active system events. Faction standing adjusts the spread. A **Black Market** section trades contraband at a premium and raises system heat. Limit orders let you post bids/asks with escrow, broker fees and partial fills. |
| **Storage** | Move cargo into per-system station storage. Capacity grows with skills, discovered systems, outposts and Storage Bay modules. Automated platform deliveries appear here. |
| **Cargo** | Inspect your own hold with per-item tier, volume and value totals. Jettison one stack or a single unit into space, then recover it with `R` near the canister. In multiplayer, transfer cargo directly to another pilot in the same system; the recipient's free space is respected and any excess is returned. |
| **Story** | The three-arc storyline hub: current chapter and objective for **The Quiet Signal**, **The Cinder War** and **The Freeholder Ledger**, accept/turn-in story operations, make ending decisions, review war fronts, inspect station needs and deliver supplies, and read every recovered codex entry. |
| **Shipyard** | Buy and switch between five detailed hulls with live model previews, install permanent upgrades, buy hull insurance, and check outpost / platform supplies. The owned-hull list shows only the current ship plus hulls stored at this station; hulls stored elsewhere stay there until you return. Hull upgrades live in a separate **Upgrades** sub-tab. |
| **Upgrades** | Twelve tiered hull upgrade lines, from core cargo/mining/drive modules through hull plating, fuel injectors, salvage manipulators, shield capacitors, targeting arrays, deep scanners, weapon calibration, trade computers and reinforced frames. Higher tiers require skills, while some lines accept a researched blueprint alternative. |
| **Outfitting** | Fit weapon, shield, engine and utility modules into slots. Each module changes live stats; removed modules stay in storage for free refits. It now lives under the **Shipyard** category. |
| **Factory Floor** | An expandable 16 x 9 to 28 x 16 physical production grid with a **3D isometric view** and 2D fallback. Place generators, refineries, fabricators, directional conveyors with visible cargo, ore inputs, market/store/freight outputs, storage racks, turrets and shields. Station-wide upgrade modules are built here too. Per-building buffers, power, raids and base defense are simulated live. |
| **Fleet** | Hire officers for permanent bonuses through a station-specific rotating roster. Hired officers appear in a separate payroll list with **DISMISS**, while the local **Available Officers** list refreshes every five minutes. Commission up to three combat escorts and buy logistics haulers that run automated trade lanes. In multiplayer it lists online pilots and the session leaderboard. |
| **Research** | Unlocks after the **Foundations** campaign step (first outpost). Spend research points from anomalies and campaign steps on blueprints that unlock recipes, modules and ships. Research points can also be funded with credits. |
| **Trade** | Live arbitrage routes between discovered systems, a remote market board with per-system buy/sell/stock/trend data, plus recent sell-price history for local commodities. |
| **Skills** | Unlocks after the **First Light** campaign step (mine 25 ore). Spend points earned from objectives and contracts on recipes, hulls, cargo/storage and jump routes. |
| **Contracts** | Five type sub-tabs — **Extraction**, **Processing**, **Delivery**, **Bounty** and **Storyline** — each showing active, available and history for that contract type. Each job carries a **DANGER** rating computed from the contract tier, system risk, required skills and your current hull, shields, modules, skills, upgrades and fitted equipment. Beat the quick-turn window for bonus credits, then press **TURN IN**. |
| **NPC Requests** | Nearby faction ships randomly hail you with time-limited trade offers or direct contract requests. Trade offers buy from or sell to your hold at a negotiated price; contract offers can be accepted into the normal contract tracker. Each hail shows **ACCEPT**, **DECLINE** and an expiry timer. |
| **Star Map** | A real clickable galaxy map: discovered systems show name, faction, ores, belts, prices, risk, events and ownership; uncharted contacts stay dim until a jump reveals them. Locked jumps show the exact missing skill/research tech and a shortcut to open it. Asteroid claims appear as green markers and player-owned factories as gold `PLAYER` markers; a filterable legend toggles core/deep-space/claims/property/pins. Right-click drops or removes a navigation pin. Seed-based frontier systems appear beyond the five core stars. |

The station window now uses a **vertical category rail**: **Industry** (Refine, Fabricate, Factory Floor), **Market** (Market, Contracts, Trade, Storage), **Personal** (Skills, Research, Cargo, Story), **Shipyard** (Shipyard, Outfitting, Upgrades, Fleet) and **Navigation** (Star Map). The Factory Floor is always visible: communal hubs show a **read-only NPC example layout** with belts, buffers and module examples, while player-owned outposts are fully editable.

Refining/fabrication rows are compact; process and description live in tooltips. Each industry tab
has a **SEARCH** bar that filters recipes by name, process, input or output, with a clear button and
a no-match state. Recipe rows also show **CRAFT INPUTS** links for any ingredient that has its own
recipe, so intermediate components such as hull plates, circuits and thrusters can be traced
directly to their manufacturing step. Each recipe has a **TRACK** checkbox that feeds its
requirements into the mission-log tracked-build panel, and locked recipes link directly to the
missing skill. Credit-gated buttons show a “need X more credits” tooltip. The Trade planner selects
any resource/consumable discovered or traded in known systems and charts its local price. The
station header **MENU** button toggles the in-game menu while docked.

The bottom **system news ticker** now scrolls continuously, keeps its position when event countdowns update, and shows a quiet “system news / no active events” feed instead of disappearing. On touch layouts it is hidden because the thumb controls own the bottom edge; the status panel and mission log still carry event and objective state. On desktop the right-side **MISSION LOG** stays above the station window; on phones it collapses to a header and is hidden while docked. While docked it switches to a combined panel showing current objectives, active contracts, the current campaign step and the three story arcs. The HUD carries a **PROPERTY** line with outpost slots, asteroid claims, online platforms and shipped ore, and player-owned outposts use gold markers on the minimap and star map.

The game opens on a main menu with **New Game**, **Continue**, **Load Saved Game**, **Options** (language, music, display mode, UI scale), a callsign/seed field, **HOST CO-OP**, **HOST VERSUS**, **JOIN** by invite code and **Quit**. In flight, **Esc** toggles an in-game menu with **Save Game**, **Load Saved Game**, **Clone Backup**, **Restore Backup**, options and **Quit to Title Screen**; the same menu is available from the station header while docked. Opening it globally pauses the simulation, including background build/economy/platform timers, and ship controls stay locked until it closes; closing it restores the previous paused state (flight resumes, or the station stays paused). A local HTTP API runs at `http://127.0.0.1:8787`; open `web/market.html` for live prices and `web/factory.html` for factory/outpost production and server data. Debug builds expose an **F10** developer context menu for invulnerability, funds, resources, system changes, ships, outposts and stations.

### Multiplayer and the dedicated server

Multiplayer is a direct host/client scaffold designed for up to eight players. The host generates an `OB1-...` invite code that encodes the LAN address, port and session token, and **copies it to the clipboard automatically** when you press HOST. Co-op and versus sessions share the same galaxy seed, and remote ships appear in the world with callsigns (versus marks them red). A future central authoritative server can reuse the same message shapes.

```powershell
# host from the main menu, or run a dedicated headless server
.\play.ps1 -Server -Mode coop -Port 8790 -Seed 12345

# append structured INFO/NET/ADMIN lines to a file
.\play.ps1 -Server -LogFile "C:\logs\orebound.log"

# connect to the running admin console from another terminal
.\play.ps1 -Admin

# admin commands: help | status | players | mods | content | log | mode <coop|versus>
#                 seed <n> | kick <peer> | say <text> | save | stop
```

The dedicated server prints its invite code, admin console address, data-API URL and log path, and
exposes snapshots at `/api/server`, `/api/players`, `/api/mods`, `/api/content`, `/api/orders` and `/api/chat`.
The admin console is a localhost TCP console on port `8788`; `-Admin` gives you a terminal client,
or connect with `nc 127.0.0.1 8788` / Telnet. Server logging defaults to
`user://logs/server.log`; `-LogFile` overrides the path, and `-Admin -Command status` runs a single
command and exits.

In flight, press `T` to open sector chat. The host relays sanitised messages to every peer.
`/who`, `/leaderboard`, `/w <pilot> <text>` and `/me <action>` cover roster, scores, direct
messages and emotes. The Fleet tab shows the same online roster and leaderboard while docked.

### Data mods

Orebound loads data-only mods from `mods/` next to the executable, from `user://mods`
(`%APPDATA%\Godot\app_userdata\Orebound\mods`), and from bundled `res://mods`. Each mod is a
folder containing `mod.json` and a `data/` directory with files named like the base data files:

```json
{
  "id": "my_mod",
  "name": "My Mod",
  "version": "1.0.0",
  "author": "You",
  "enabled": true,
  "load_order": 100,
  "data_dir": "data"
}
```

Mods can add or override items, recipes, systems, ships, skills, contracts, factions, events,
modules, blueprints, haulers, officers, anomalies, contraband, campaign steps, factory modules,
locale strings and market data. Dictionaries merge recursively, arrays with `"id"` entries merge
by id, arrays without ids append, and later `load_order` values win conflicts. Mods are data-only:
runtime scripts and scenes are not loaded from mod folders. The bundled `mods/example_mod` is
disabled by default; set `"enabled": true` to see an added item and recipe. Use the admin `mods`
or `content` command, `/api/mods` or `/api/content` to confirm what loaded. Multiplayer peers with
different content hashes are rejected before joining, and startup validation reports broken
references or ID collisions. See `mods/README.md` for the full authoring notes.

### Account, cloud and Steam planning

The current build remains local-only: one local save, no social login and no Steamworks runtime.
Requirements analyses for the next platform step live in:

- `docs/account_linking_requirements.md` - profiles, social identity linking, cloud saves, privacy,
  security and migration from the current save.
- `docs/steam_integration_requirements.md` - Steamworks onboarding, store listing assets, build
  review, Steam Cloud, achievements, Steam Deck and release operations.
- `docs/data_architecture_review.md` - content stores, data-driven coverage, stable-ID policy,
  validation and content-hash compatibility.

These are planning documents; none of the external account or Steam features are implemented yet.
The content validator, content hash and data-driven skill effects are implemented.

The station window can be dragged by its header and resized vertically from the lower-right grip,
but its width is fixed to the space left of the mission-log gutter. Every Refine, Fabricate, Factory,
Market, Contracts, Trade, Storage, Skills, Research, Cargo, Shipyard, Outfitting, Upgrades, Fleet
and Star Map page uses that same content column. Long labels automatically wrap, long-value rows
expand their text area, and action buttons stay inside the pane; every page is audited at the
narrow layout so text and buttons cannot spill past the right edge. It re-clamps and reflows when
the application window is resized or moved to a different monitor, so the panel and mission log
stay inside the visible viewport. Behind it, an animated
**station vista** renders a planet, orbital ring, solar wings, docking trusses and drifting traffic
with the station's accent colour. The active tab is preserved when a button press rebuilds the UI.
The flight HUD's mission log is always visible on desktop; on phones it collapses to a header and
expands on tap. In flight it uses **OBJECTIVES**, **CONTRACTS** and **CAMPAIGN** tabs, and while
docked it becomes a combined panel showing all three current sections. Its personal-info line
carries reputation, skill points, active/total contract slots and completed/failed counts, so the
contract board itself can stay focused on jobs. Completed objectives linger for five seconds before
leaving the list. Notification toasts appear as a bottom snackbar on phones and a top bar on desktop.

Gamepad users can switch station tabs with LB/RB, navigate buttons with the D-pad, close with
B, focus the 2D factory grid with the **Focus Grid** button, move the factory cursor with the
D-pad and place with A. Language is selected from the main menu **Options**; all static station,
factory and HUD labels route through `Loc.t`/`Loc.localize`. The factory floor defaults to a 3D
orthographic isometric view with a one-click switch to the 2D grid; anomalies are salvaged directly
from the ship with `R`.

The player ships and stations are layered procedural top-down models: angular armour plates,
panel seams, greebles, twin-prong capital bows, glowing engines, segmented industrial rings,
solar wings, processing blocks, docking bays and defense turrets. They are original geometry
inspired by industrial top-down sci-fi concept boards rather than imported image assets.

---

## The real-world material chain

Every recipe in `data/recipes.json` is annotated with the actual process it models.

| Input | Process | Output |
| --- | --- | --- |
| Coal | Coking (destructive distillation) | Coke |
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
- The Star Map is a real canvas: discovered systems reveal full intel, while uncharted contacts
  stay dim and unnamed until you jump. The current system, jump lanes and claimable status are drawn
  directly on the map.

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

`data/factions.json` defines three trading powers: the **Concord Mining Guild**, the
**Freeholder Collective** and the **Cinder Syndicate**. Every system has an owner and visible
faction traffic. NPC miners, traders and fabricators fly independently, cut rocks, buy and sell
cargo and run production. Their actions feed the same supply/demand model as yours.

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
`/leaderboard`, `/w <pilot> <text>` and `/me <action>`. The Fleet tab lists online pilots and the
session leaderboard, and `/api/orders` plus `/api/chat` expose exchange and social snapshots.
See `docs/feature_comparison.md` for the full comparison and the remaining gap list.

### Skills, ships and storage

- Objectives and contracts award **skill points** and reputation.
- The **Skill Tree** unlocks after the **First Light** campaign step (mine 25 ore).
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

### Cargo manifest, jettison and transfers

The **Cargo** page under Personal lists every item in your own hold with its tier, category,
unit volume, total volume and appraised value. Each row can jettison one unit or the whole stack
into space as a recoverable cargo canister; fly close and press **R** to recover it, subject to
free cargo space.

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

Pirate raiders now spawn in every system and will close and fire on you. Your ship has a
regenerating **shield** and a forward weapon:

- press **Space** to fire at the nearest hostile inside weapon range;
- shields absorb damage first and recharge after four seconds out of fire;
- kills pay a credit bounty and count toward bounty contracts and the campaign;
- destroyed raiders drop cargo scaled to hull size: small ships drop a few basic materials,
  medium ships drop refined components, and large wrecks drop multiple high-value components;
- **starter and core systems** now have a calmer ambient cadence: Sol starts with at most
  one raider, then roughly one spawn every 90–150 seconds with a cap of three; other core
  systems use a 60–100 second cadence with a cap of five. Frontier systems keep the higher
  90–180 second cadence and cap of six. War fronts still add pressure, but at a slower
  35–60 second cadence;
- every accepted **bounty/clearance contract** creates a deterministic pirate POI in the
  target system and spawns a dedicated raider pack around it; the site and pack are marked
  on the minimap, and those kills count toward the contract;
- firing your weapon or taking hostile fire starts a **combat lock** that lasts ten seconds
  after the last shot; while locked, stations refuse docking and the HUD shows the remaining
  combat time, so you cannot escape a fight by docking mid-battle;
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

`data/modules.json` defines thirteen modules across weapon, shield, engine and utility slots.
Buying a module fits it immediately; removing one stores it for free refitting. Effects are
live: cargo pods, mining arrays, drive tuners, fuel scoops, targeting cores, salvage rigs and
two shield tiers. Outfitting is grouped under the **Shipyard** category alongside hull upgrades
and the fleet.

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

Every system spawns two to five hidden **anomalies**: derelict freighters, unstable wrecks,
xenoliths, ghost beacons and hulk clusters. Their type and position are randomised per galaxy
seed, so an unstable wreck is not always in the same place in every run, while staying stable
within a save. Anomalies stay off the minimap until the ship is within scanner range; fly close
and press **R** to salvage. Each site has deterministic loot, credit and research payouts and a
possible hull hazard, and is marked resolved permanently in the save.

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

### Audio, controller and localisation

A procedural audio autoload synthesises short UI, laser, hit, jump and alarm tones without
binary assets (skipped under the headless server). Movement, mining, docking, scanning,
deploying and firing all have keyboard and gamepad bindings. `data/locale.json` ships English
and Spanish strings for HUD labels, station tabs and section headers, with `Loc.t(key, fallback)`
providing English fallback.

---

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
| Online chat and leaderboard | EVE, Elite, No Man's Sky | **Implemented** — sector chat, whispers, `/who`, `/me`, session leaderboard, Fleet list and API feeds |
| Corporations / guilds | EVE, Elite, No Man's Sky | **Missing** — next social slice: tags, invites, roles, shared bank and corporation chat |
| Player-to-player trade / posted contracts | EVE, Elite, Star Citizen | **Missing** — next economy slice: host-validated secure trade and escrowed player contracts |
| Smuggling, piracy risk, contraband | Starsector, EVE | **Implemented** — black market, contraband heat, customs scans, confiscation and fines |
| Audio, music, localisation, controller | All commercial titles | **Partial** — procedural SFX, full gamepad menu/grid navigation, and English/Spanish static UI text; no recorded music and dynamic generated strings remain English |
| Multiplayer | EVE Online | **Scaffolded** — direct host/client invite codes, eight-player capacity, co-op/versus modes, remote ship proxies, headless dedicated server, admin console and server APIs; full state authority and central matchmaking remain future work |
| Galaxy scale, belts and claims | Elite, EVE, X4 | **Implemented** - 3.5x scaled systems with multiple planets, static core mining/commerce stations, named belt rings, communal Sol, purchasable asteroid claims and one player factory per system |
| Seed-based procedural frontier | No Man's Sky, Elite | **Implemented** — deterministic deep-space systems, high-risk tiers, deep-space jump charts and map positions |

The highest-value next slice is the remaining social/economy layer: corporations with shared
banks, secure player-to-player trade, escrowed player contracts, and a host-authoritative shared
order book. The long-term infrastructure goal remains server-owned economy ticks, persistent
player factories, interest management and central matchmaking.

See `docs/feature_comparison.md` for the full reference-game matrix and prioritised gap list.

---

## Project layout

```
project.godot              Godot project + autoloads + window settings
build_mobile.ps1           Android/iOS export helper (see docs/MOBILE.md)
.github/workflows/         CI, issue triage, autofix, feature list and nightly release
.github/ISSUE_TEMPLATE/    Bug and feature issue forms
scripts/ci/                Python automation and Godot install scripts for Actions
tools/report_relay/        Cloudflare Worker for anonymous client reports
docs/MOBILE.md             Android Studio/JDK 17 and macOS/Xcode build guide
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
    remote_ship.gd         Lightweight remote-player proxy for co-op/versus sessions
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
    touch_controls.gd      Android/iOS multi-touch stick and action buttons mapped to InputMap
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
http://127.0.0.1:8787/api/players
http://127.0.0.1:8787/api/health
```

Open `http://127.0.0.1:8787/` in a browser for links to both auto-refreshing pages, or open
`web/market.html` / `web/factory.html` directly. The market page shows buy/sell prices, stock,
pressure and event modifiers; the factory page shows factory status, module health,
per-item/per-recipe production rates, asteroid claims, platform reserves, and connected-player/
server data. Both pages refresh automatically and use CORS-friendly JSON.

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

## Crash reports and the in-game bug reporter

Orebound has two reporting paths, both driven by `Reports` and `data/reporting.json`:

- **Automatic crash capture.** On the next launch after an unclean shutdown, the previous
  session heartbeat and the tail of `orebound_debug.log` are packed into a `[Crash]` issue.
  It is queued first in `user://reports/pending/` and uploaded when a transport is available.
  Duplicate session IDs are remembered so one crash is never filed twice.
- **Manual bug report.** The title screen and the in-game **MAIN MENU** both have a
  **REPORT A BUG** button. The dialog captures the current viewport, attaches tech info
  (version, channel, OS, CPU, GPU, renderer, display, locale, system, ship, network state,
  mods), the last 240 debug-log lines and the screenshot, then files a `[Bug]` issue.

Reports are queued locally before any network call. Upload transports are tried in order:

1. `OREBOUND_REPORT_ENDPOINT` (or `endpoint` in `user://orebound_reporting.json`) — a relay
   that opens the issue for you. This is the recommended transport for distributed builds
   because no GitHub credential lives on the player's machine.
2. `OREBOUND_GITHUB_TOKEN` / `GITHUB_TOKEN` — direct GitHub REST API. The reporter creates a
   `crash-reports` branch for screenshots and references their raw URLs in the issue body.
3. An authenticated GitHub CLI (`gh`) on the machine, used from a worker thread.
4. No transport — the report stays queued and the manual dialog offers a prefilled
   `github.com/.../issues/new` URL so the player can file it in a browser.

**Production policy.** Automatic crash reporting defaults to **on** for `alpha`, `beta` and
`rc` builds and **off** for production. Players can toggle `AUTO CRASH REPORTS` and
`REPORT LOGS` in Options at any time; the choice is stored in `user://orebound_reporting.json`.
Manual reporting is always available. No token, save file or personal username is included in
a report. See [docs/REPORTING.md](docs/REPORTING.md) for the payload, relay contract and
security notes.

### Public anonymous reporting and GitHub automation

The repository is public and accepts anonymous reports through the small Cloudflare Worker
in [`tools/report_relay`](tools/report_relay/README.md). The Worker holds a fine-grained
GitHub token, uploads screenshots to the `crash-reports` branch and opens the issue. Point
clients at it with `OREBOUND_REPORT_ENDPOINT` or `endpoint` in `data/reporting.json`.

Issue automation is documented in [docs/AUTOMATION.md](docs/AUTOMATION.md):

- new bugs/crashes are labelled and linked to a `feature-request` issue because a bug is
  treated as evidence of a missing capability;
- [`docs/FEATURE_REQUESTS.md`](docs/FEATURE_REQUESTS.md) is regenerated from open
  `feature-request` issues;
- issues labelled `autofix` (or trusted authors when `AUTOFIX_ENABLED=true`) get an
  automated fix PR that must pass the full headless suite before the branch is pushed and
  the issue is closed;
- `.github/workflows/nightly.yml` builds Windows, Linux, Android and an iOS Xcode project
  every night and publishes a `nightly-*` prerelease.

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

The current suite is **722 checks, 0 failures**.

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

---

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
`mined`, `item`, `credits_earned`, `outposts`, `skills`, `contracts`, `systems`.

---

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

All ten local roadmap items — belt logistics, factory damage, physical logistics, outpost
progression, faction warfare, deeper economy, presentation, ship fitting, persistent UI and
accessibility — are implemented and covered by the test suite. The newer galaxy-scale, claims,
seed-based frontier, factory API and eight-player host/client/server scaffold are also in place.

**Out of scope:** cloud saves and profiles (versioned cloud slots, Steam Cloud/WebDAV sync) and
a fully authoritative central multiplayer backend with matchmaking.
Content updates still use the versioned local save migration in `scripts/services/save_service.gd`.

## Credits

Design and code generated for this project. Godot Engine 4.7.2 (MIT licence).
