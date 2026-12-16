# Changelog

## Unreleased

- Manual and autopilot turning is now slower and eased with angular inertia: hull turn
  rates are scaled to about half speed, acceleration ramps up over roughly half a second
  and releasing the key brakes smoothly instead of snapping the hull to a stop. The 3D
  chase camera inherits the smoothed rotation.
- Texture polish pass across the full stage 3/4 model catalog (all 74 individual models):
  stronger local contrast and richer paint, grime/weathering variation, edge wear, crevice
  darkening, subtle scratches, stronger normal depth, varied roughness/metalness and a soft
  emissive halo around lit strips; asteroid sets gained mineral mottling, crack/vein networks
  and crystalline/exotic emissive veins. Re-run scripts and embedded GLB images are kept under
  `tools/art/orebound_stage4/`.
- Planets are now textured: every system planet has generated 1024x512 equirectangular
  albedo/normal/roughness maps and a pre-lit 512x512 2D disc sprite (oceans, continents, cloud
  systems, polar caps, cratered moons, fractured ice worlds and banded gas giants). The 3D
  flight backdrop maps them onto 48x24 spheres with additive fresnel atmosphere shells and slow
  rotation; the 2D backdrop draws the matching disc sprites.
- Fixed the pinned active-recipe progress bar disappearing after the Star Map's
  **Local System** sub-tab had been opened; production pages no longer inherit that
  star-map sub-tab flag when deciding whether to show the progress panel.
- The mission log's selected objective now shows a compact required-resources list
  (cargo plus current-system station storage) instead of the long hint paragraph, and
  objective progress counts station storage alongside cargo. Added the **M** hotkey to
  open/close the paused local system map, which now shows a live ship cargo panel
  (`used / capacity`, free space and every carried item stack).
- The Shipyard's **REFUEL** section now also lists **HULL REPAIR** with current hull,
  percentage and repair cost, so hull restoration sits alongside refuelling.
- Hostile kills no longer delete salvage when the cargo hold is full: overflow loot is
  dropped at the wreck as recoverable cargo pods that can be collected once space is
  freed, and pod pickup still pays credits even if the item cannot fit.
- Objects no longer clip: station, ship, asteroid, large-asteroid and anomaly 3D models
  are scaled to their collision footprints, stations and anomalies carry solid hulls,
  moving ships separate from each other and are pushed clear of obstacles, debris
  spawns only in clear space, and NPC/logistics routes start clear of station hulls.
  Headless suite grew to 1204 checks (0 failures).
- Updated the 3D flight catalog with the supplied stage 3/4 individual models: all 16 player
  hulls, 18 asteroids across 6 families (ferrous, silicate, carbonaceous, icy, crystalline,
  exotic), pirate S/M/L/XL raiders, per-faction patrol/escort ships, civilian miner/trader/
  fabricator and logistics hauler, six station models plus outpost, mining platform and
  jump gate, seven anomaly models mapped onto all existing anomaly ids, three cargo pod
  variants, claim beacon, navigation buoy and five debris models. Added deterministic
  non-colliding wreck/belt debris clusters with 2D fallback art and 3D mirrors, deployed
  mining platform meshes on large asteroids, new anomaly/cargo/portal visuals and copied
  the supplied 13 VFX textures into `assets/art3d/vfx/`.
- Added a thrust-reactive 3D engine plume to the player ship: while the engine is under thrust,
  layered additive exhaust cones extend and flicker behind the hull and the engine glow/light
  brightens, then fade out when coasting.
- Destroying the last hostile now immediately clears the combat lock so docking and the mining
  view are available again without waiting out the ten-second hold timer. The active refining
  or fabrication job is now pinned above the scrolling recipe list with a live progress bar and
  an **ADD RUN (+1)** button while materials allow more runs on that job. Selecting a local
  destination on the Star Map now highlights it in flight with a world-space beacon/ring (2D and
  3D), a screen-space HUD ring and label, and a pulsing minimap marker.
- Added player-founded NPC corporations: 500 cr founding, three upgrade levels expanding crew
  and fighter caps, rotating station applicants with levels, combat styles, personalities,
  salary asks/floors and counter-offers, fighter and mining pilots with XP/levels, morale, pay
  demands, dismissal/leaving, spare hangar hull assignments and permanent loss of assigned
  hulls. Escort nodes mirror assigned hull sizes and pilot records; corp miner nodes fly
  visible independent mining runs that deliver to station storage and can be ambushed by
  pirate packs. Corporation state is local per player in multiplayer and saved.
- Added frontier exploration and pirate powers: Rustjaw Gangs and Hollow Syndicate factions with
  hostile standing, territory sales-tax rates and new raider/stalker enemy archetypes. Fixed
  risk-banded wreck fields, rich ore caches and abandoned stations now spawn in tier 2+
  systems with depth-scaled payouts (up to 1.6x). Commodity sales deduct territory tax as a
  separate line and return net proceeds; ten deterministic pirate outpost stations are
  distributed across frontier systems with dock/repair/trade services and an Agency tab.
  Hostile contacts start unidentified until scanned or tracked; 3D enemy health bars stay
  hidden until identification.
- Overhauled warp travel: jumps now spool for ~2 s with a charging drive and growing radial
  streaks, transition through a ~1.2 s high-speed tunnel under a full-screen warp overlay and
  arrive with a fade 3000 simulation units short of the destination hub. The arrival HUD shows
  live remaining distance and top-speed guidance; portal, Star Map, station and autopilot
  jumps use the new flow while direct `Game.jump_to` remains available for tests and saves.
  Added an FMOD `WarpSpool` event (21 events total) and a procedural fallback sweep.
- Added a visual pass for the Star Map, local System Map and local map overlay (starfields,
  glow and ray effects, faction territory shading, orbit rings, illuminated jump gates and
  animated route travelers) plus exploration-site markers. Desktop stations now open a
  standalone movable/resizable **Cargo & Storage** window with grid/list toggle, procedural
  item icons, tooltips, drag-drop transfers, persisted position/size and view mode; mobile
  keeps the inline cargo page. Mining drones now show extraction-cycle progress rings in both
  2D and 3D mining views. Headless suite grew to 1204 checks (0 failures).
- Upgraded the graphics-phase1 track to Godot 4.8 and the Forward+ renderer. Android/mobile
  export was dropped; releases now build Windows and Linux only.
- The 3D flight view is now the default presentation (including for older saves without the
  view setting); the 2D view remains available from the VIEW toggle.
- Added an experimental 3D flight presentation (`--flight3d` or the **VIEW** option) that mirrors
  the existing 2D simulation into a procedural 3D scene with a chase camera, lighting and outlines.
- Processed the supplied AI ship lineup into a 17-ship pack (split, centered, +X forward,
  simplified, shared texture) and integrated it into the 3D flight view.
- Processed the supplied pirate/faction lineup into a 19-ship pack. Pirates use S/M/L/XL
  models; Concord, Freeholder and Syndicate patrols/escorts use faction-specific models.
- Processed the supplied environment scene into a 16-object pack used for stations, asteroid
  fields, logistics haulers, anomalies and signal buoys in the 3D view.
- Added the stage 2 procedural ship assets: 16 per-hull GLB models in `assets/art3d/hulls/` with
  three distance LODs, 2K PBR textures and convex collision hulls (stripped at load), mapped by
  ship id through `ShipModelLibrary` so every player hull renders its own model. Also added the
  `ferrous` asteroid family (`ferrous_a/b/c`) for iron-family ore rocks and the new `nav_buoy`
  model for signal beacons, with their generator, report, manifest and previews kept under
  `tools/art/orebound_stage2/`.
- Polished the 3D presentation: asteroid ore/volatility tags, a focused 3D asteroid in the mining
  view, surface-clamped mining-beam impacts, visible player/hostile weapon beams, 3D ship-death
  explosions, mouse-wheel camera zoom, MSAA/anisotropic hull filtering, range scanning for nearby
  asteroids, and wandering NPC paths with separation to stop hulls overlapping.
- Kept planets and the local star below the flight plane so ships pass over them instead of
  clipping through their surfaces. The mining asteroid now rotates in step with its ore-patch
  overlay, and the beam reaches ore patches again while still stopping on barren rock.
- Reduced FMOD command traffic by only updating listeners, engine pitch/volume, music fades and
  positional loops when their values actually change, and limited FMOD logs to errors.
- Fixed silent FMOD playback by driving `FmodServer.update()` every frame and selecting a working
  desktop output driver. Asteroid tags now refresh after scanning/mining, and signals, cargo and
  anomalies are prioritised over nearby asteroids when scanning (including from the mining view).
- Added a destructible 3D-pixel asteroid to the 3D mining view: a voxel body with ore-patch voxels
  coloured by ore type, outer rock erosion from stone mining, voxel removal as patches deplete,
  and projected patch hit-testing so aiming and the mining beam stay aligned. Pixel art is limited
  to this view; ships, stations and the rest of the 3D presentation keep their existing models.
- Expanded the 3D mining asteroid with a finer 35-step voxel grid and a fuller, larger body, random
  ore patches distributed over the whole surface, and right-drag rotation. The laser now destroys
  the individual blocks it hits (ore or rock) without shrinking the asteroid, reveals glowing
  fissure marks that spread as instability rises, and highlights the hovered ore patch in the
  world, with its name and patch-list row. Added 3D enemy ship health bars (with shield strips) and
  right-drag camera rotation in the 3D flight view.
- Refined the 3D mining asteroid again: 55-step voxel grid with smaller, tighter blocks and a
  smooth low-frequency body shape; rock and ore colours are now derived from the main-view
  asteroid model selected by `PropModelLibrary` (sampled from its base-colour texture). Active
  mining emits rock/ore chips and sparks at the laser impact point, and mining a volatile ore
  patch adds small cosmetic-only explosions while the beam is held.
- The 3D flight camera now rotates smoothly back to forward-facing when forward thrust resumes
  after a right-drag camera turn. Flight zoom-out range was increased by 25% to 3.25x with
  progressive detail reduction (SSAO/shadows/glow/MSAA, labels and minor props), and scrolling
  down again at the limit opens a paused full-screen local system map with ESC to return.
- Asteroid field generation now reserves larger separation from special sites (anomalies,
  signals, pirate POIs, jump portals, planets, stations and large asteroids), uses wider
  asteroid spacing and retries with best-candidate placement; newly spawned specials also keep
  their own separation from existing sites.
- Integrated FMOD Studio with a 20-event placeholder bank set, semantic buses (Music/SFX/UI/
  Ambient), positional 3D events, looping engine/mining/ambience beds and explore/combat music
  crossfades. The original procedural audio remains the fallback when the extension or banks are
  unavailable. Added the FMOD startup logo and in-game credit required by the Indie licence.
- Set the presentation direction to true 3D with a desktop-only procedural placeholder pass until
  an art budget exists, and selected FMOD/Wwise-class middleware for the audio overhaul.
- Rebalanced galaxy generation: new galaxies spread generated systems across tiers 0-8 so the list
  no longer has a single tier-0 and tier-1 entry. Tiers 0-4 gain core systems with matching risk
  and jump unlocks instead of appearing only once.
- Added admin spawn/grant controls to the console and dashboard: ships, stations, cargo pods with
  materials/credits, and direct item or credit grants. Commands can target a specific connected
  pilot (`peer <id>` or the dashboard selector); a dedicated server defaults to the first client.
- The dedicated server is no longer registered as a player: it is excluded from online counts,
  the player roster, the dashboard and station leaderboards. Eight real clients can join.
- Sector chat now stays visible inside the station UI, anchored to the bottom-left corner, either
  expanded or minimised, and can be opened with **T** while docked.
- Random anomaly sites now render type-appropriate procedural models: freighter and warship
  wrecks, hulk clusters, research caches, beacons, rifts and crystalline xenoliths.
- Runtime server mods can be deactivated from the dashboard **MODS** tab. Deactivation restores the
  base content hash and reconnects pilots. Added `mods/support_repair.mod.json`, which repairs
  nearby friendly/civilian NPC hulls for credits, and `mods/t0_platforms.mod.json`, which allows
  factories, claims and mining platforms in tier-0 systems.
- Server admin broadcasts are now labelled `[Server-Admin]` in chat and notices.
- Unified online sessions: the co-op/versus split and mode command are gone. Every session shares
  one galaxy, and player-vs-player damage is only accepted in tier 2+ systems (tier 0-1 is safe).
- The dedicated-server dashboard now renders every read feed graphically: market prices, spreads,
  stock and pressure; factory power, health, module grids and production; order-book depth; player
  credit bars; chat/leaderboard; galaxy tiers and PVP zones; mod cards and content-count charts.
- The dedicated-server startup banner now prints `.\play.bat -Stop` for a clean shutdown.
  `.\play.ps1 -Stop` is a one-command shortcut for the same thing. The launcher also filters
  Godot's known `Unreferenced static string` shutdown lines, which are engine teardown noise
  produced by a forced Ctrl-C rather than a game error.
- The dedicated-server dashboard **MODS** tab can browse to a runtime mod file and activate it.
  Activation applies the patch live, notifies connected pilots and reconnects them with the new
  content hash; late joiners receive the patch during handshake.
- Added `mods/test_green_npcs.mod.json`, a dashboard-activated test mod that forces all NPC ship
  colors to green. It is inactive until activated from the server page.
- **Esc** now always opens the in-game menu, including while docked. Departing a station is done
  with the **DEPART** button; the old Esc-to-depart shortcut was removed.
- Objective and mission descriptions now give general instructions instead of listing specific
  keys or controls.
- Joining an invite now opens a pilot prompt for callsign and portrait. Callsigns are unique,
  one player per machine/connection is enforced, and admin kicks return the pilot to the main
  menu. Clients joining a session stop their local web API.
- Sector chat moved to the bottom-left and can be minimised. The old controls info panel was
  removed. Docked stations place the mission log on the left with chat below it and align the
  station pane to the right.
- The dedicated-server dashboard now has tabs for overview, players, markets, factories,
  orders, chat, content, logs and admin.
- Added a live dedicated-server dashboard at `/server.html?token=...` with the player list,
  server stats, debug-log tail and an admin command console. Admin mutations require the
  per-session token.
- Added a host-authoritative **social ledger** for corporations, player-posted contracts and
  secure pilot trade. Single-player uses a local ledger; hosts and dedicated servers own the
  authoritative copy.
- Corporations support tags, invites, roles, a shared credit bank and corporation chat.
- Player supply contracts escrow the reward and clear cargo/reward through the host.
- Secure trade escrows both sides and swaps credits for cargo atomically.
- Added a host-owned shared order book with escrowed buy/sell orders and crossing-order
  matching.
- Added corporation territory influence: fortify systems, control the highest-influence
  system and earn a jump discount there.
- Manufacturing queues now survive save/load, keeping the active job and up to five
  queued jobs.
- Planets can host surface colonies with three upgrade tiers; colonies extract a
  deterministic ore and ship it to station storage or the factory delivery point.
- Escort wings gain wedge, line, echelon and box formations plus screen, attack and hold
  standing orders, selectable from the Fleet tab.
- The Star Map can plot and save multi-jump waypoint routes; with an Autopilot Core the ship
  flies to the jump portal and folds through each waypoint automatically.
- Flying into an asteroid now damages the ship, scaled by impact speed; shields absorb
  the hit first and collisions do not trigger the combat docking lock.
- Coke can replace coal as a recipe catalyst at 0.3 units per coal (rounded up), except in
  recipes that produce coal or coke themselves.
- Every system has a physical jump portal at the charted edge, guarded by a Bastion station
  and patrol ships. Press **J** inside the portal to jump to a Star Map destination or pick
  one from the routed-system list.
- Patrols now sweep asteroid belts between deterministic waypoints instead of orbiting the
  hub.
- Added NPC mining outposts, planetary research caches, micro-jump encounters and hidden
  unscanned ore, and removed the initial pirate spawn at game start.
- The opening objective chain now includes a hull-plate material gathering step.

## 0.4alpha9 graphics preview

Graphics-preview build from the `graphics-phase1` branch for the 0.4alpha9 build
train. Mirrors the intro redesign with the filmic presentation stack, the
reference-sheet art pass and the station/hull scale changes.

## 0.4alpha9 - alpha release

- Rebuilt the opening objective chain as a five-part tour of the starting system:
  basic mining and industry, basic upgrades, a hull-license choice, a trade run, then a
  new-ship route and the first jump out.
- Upgrade objectives now list the ore value of each recommended module next to its credit
  price, so you can see what a cargo pod, mining array or weapon costs in materials.
- Added a hull-license objective that accepts either the S-class mining or combat license,
  so the intro branches by playstyle.
- Added mining and combat ship-route objectives: mining hulls fit a specialty mining module,
  while combat hulls prove themselves against pirates.
- The mission log now groups the current part, shows its part title and completion count,
  and only advances to the next objective when the current one is done.

## 0.4alpha6 graphics preview

Graphics-preview build from the `graphics-phase1` branch for the 0.4alpha6 build
train. Adds the filmic presentation stack, the reference-sheet art pass,
station/hull scale changes, and the fixes listed under Unreleased.

## 0.4alpha6 - weekly release

Automated weekly build.

## 0.4alpha5 - weekly release

Automated weekly build.

## 0.4alpha4 - weekly release

Automated weekly build.

## 0.4alpha3 Ã¢â‚¬â€ weekly release

Automated weekly build.

## 0.4alpha2 Ã¢â‚¬â€ weekly release

Automated weekly build.

## 0.4alpha1 Ã¢â‚¬â€ weekly release

Automated weekly build.

## 0.4alpha8 Ã¢â‚¬â€ alpha release

- (Fork `graphics-phase1`) Stations render 10% larger for a stronger sense of
  scale while the docking radius stays exact. Hull class scale now spans S 0.78,
  M 1.18, L 1.72 and XL 2.25-2.35, roughly doubling the old S-to-XL spread.
  Added a `--ships` screenshot lineup.
- Tracked refining recipes now resolve their inputs back to base ores and show gold direction
  markers to asteroids carrying those ores. The minimap pulses the same rocks.
- Redesigned early refining and fabrication around four ore roles: **metal**, **mineral**,
  **catalyst** and **special**. Every recipe now has at most four ingredients, one per role,
  and all recipe ores are abundant in tier-0 systems.
- Collapsed the early chains: aluminium, ceramics, glass, circuits, hull plates and thrusters
  use direct role-based inputs instead of deep intermediate trees.
- Outpost Kits remain a tier-1 goal, while the tier-0 ship chain now ends with constructing a
  larger hull. Added a `shipwright` objective for the first constructed ship.
- Replaced the separate refine and fabricate job panels with one production queue that shows
  the active recipe's progress and up to five queued requests horizontally. Clicking the same
  recipe again adds runs to its existing queued request instead of creating a new one.

## 0.4alpha7 - alpha release
- Asteroids now yield **stone** when the mining beam is aimed at the body outside the ore
  patches. Stone refines into limestone (3 stone Ã¢â€ â€™ 2 limestone), opening a second supply route
  for flux, glass and ceramics.
- Cutting stone can start fractures. Structural instability accumulates per asteroid, warns at
  75%, and collapses the rock at 100% even when ore patches are still full.
- Expanded the opening objective chain from six steps before deployment to fifteen. New
  pilots are now walked through coal and hematite, coking, iron and steel, the Bayer and
  aluminium chain, ceramic insulators, hull plates, circuits, thrusters, a first station
  contract and the Outpost Kit before they deploy a platform. Every step names the station
  tab and inputs in its hint.
- Added four weapon classes: guns, missiles, plasma and drones. Each class has
  S/M/L/XL mounts whose damage, range, salvo, splash and cost scale with the
  hull class. Missiles travel and hit on arrival, plasma splashes nearby
  raiders, and combat drones fire on their own. Mining drones are the support
  variant: they add extraction speed and fly around the target rock in the
  mining view.
- Outfitting now has a module preview. Selecting a module shows before/after
  stats with green benefits and red drawbacks before you buy or fit it.
- Removed the iOS release asset and macOS export job from both the production
  and graphics branches. Releases now ship Windows, Linux and Android only.
- Tier-0 base ores (coal, hematite, chalcopyrite, bauxite, quartz, limestone and
  ice) are guaranteed in the first belt of every core and generated system,
  including systems restored from older saves. This keeps every tier-0 recipe
  craftable without hunting a missing ore.
- Asteroids can now carry up to four ore types, and each rock contains 25% more
  ore.
- Combat audio is positional and short-range. Cannon pulses replace the old
  laser tone, ship destruction adds an explosion, and core collapse has its own
  long descending rumble.
- Docked stations keep the tabbed mission log instead of switching to a single
  combined log, so objectives/contracts/campaign/story tabs remain usable.
- Saving from the pause menu now prints `SAVE FILE // SAVED <time>` in the menu,
  so the confirmation is visible above the pause shade.
- The market has separate BUY and SELL tabs. The SELL tab lists both ship cargo
  and station storage, and storage stacks can be sold directly.
- (Fork `graphics-phase1`) Rebuilt the procedural art from the supplied reference
  boards: six asteroid ore families, six player/NPC hull silhouettes plus six
  pirate silhouettes (`hull_art.gd`), and six station archetypes (transit,
  bastion, refinery, research, habitat, shipyard). Added `--hub`, `--combat`
  and `--gallery` screenshot presets, the last staging all six station
  archetypes side by side. All art remains procedural; the sprite seam still applies.
- (Fork `graphics-phase1`) Presentation is split from simulation for ships,
  stations and asteroids. Drawing lives in `scripts/world/views/`, optional
  `assets/visuals/<kind>/<id>/` albedo/normal/specular sets are resolved by
  `VisualAssets`, and every object falls back to the existing procedural art when
  a set is missing or the visual tier is low. Added a `--belt` screenshot preset
  and `tools/capture_visuals.ps1` for manual visual regression.
- (Fork `graphics-phase0`) Added an optional filmic presentation pass: a procedural
  nebula backdrop, glow and colour grading, a soft vignette, brighter colour-varied
  stars with halos, and 2D practical lights on stations and the ship engine. A
  `VISUALS` setting cycles auto/high/balanced/low in the main and pause menus; auto
  uses high on desktop and balanced on mobile, and low restores the flat renderer.
- CI and release workflows use the Node 24 action majors (`checkout@v7`,
  `setup-python@v7`, `setup-node@v7`, `cache@v6`, `upload-artifact@v7`,
  `download-artifact@v8`, `setup-java@v6`), removing the Node 20 deprecation notices.
- Save files now migrate explicitly through schema version 3. Older saves receive safe
  defaults for newer fields, and unknown fields from a newer build are preserved and written
  back instead of being dropped.
- Release asset download counts are collected from the GitHub Releases API into
  `docs/RELEASE_DOWNLOADS.md` every six hours.
- Added a GitHub-release update checker and installer. The game checks the latest release
  at startup and from the main/pause menus; Windows and Linux download the matching binary,
  verify the release SHA256SUMS entry, then replace and relaunch through a small exit-waiting
  helper. Android opens the APK download for the system installer and iOS opens the release
  page.
- The ambient score was rebuilt: slow four-chord pads with detuned stereo voices, a sparse
  bell arpeggio and a low pulse replace the old single tonal drone. Combat adds a heartbeat
  bass and tightens the arpeggio; the music toggle still controls it.
- The local market API now logs a quiet retry notice when port 8787 is already owned
  by another instance, and retries every ten seconds instead of raising a crash-log error.
- Issue triage now reads the live label set before commenting, preventing duplicate
  triage comments when label events race the first run.
- Both star maps support mouse-wheel and pinch zooming. The local system map now selects
  stations and asteroids on click/tap, shows their tier or ore composition, and can set the
  selection as a saved flight destination.
- A destination marker points toward the selected station or asteroid in flight, showing
  its name and distance; destinations in another system display a jump prompt instead.
- Refine and fabricate buttons now stay usable while a job runs: clicking again adds that
  recipe to a six-slot craft queue, and the active panel shows how many jobs are waiting.
- Pirates now choose the nearest target among the player, faction NPC ships, patrols and
  escorts instead of always chasing the player. NPC ships can be damaged and destroyed.
- The mission log is split into **Objectives**, **Contracts**, **Campaign** and **Story**
  tabs. The Story tab shows only the next unlocked/active story mission and keeps the
  Cinder War hidden until it triggers. A fixed progress line sits above the clearer
  REP/SKILLS/PTS and contract-slot footer.
- Derelict and wreck sites spawn in a closer search band as well as the deep band, with at
  least one wreck guaranteed per system. A screen-edge arrow points to the nearest noticed
  wreck that is still off-screen, with its name and distance.
- Departing a station below 50% fuel opens a refuel offer showing the full-tank price, with
  options to refuel and depart, depart anyway, or stay. The station header and HUD also
  flag low fuel.
- Refining that finishes after undocking now delivers its output to the origin system's
  station storage. If storage is full, the overflow is sold at the local market with a
  notification showing the item count and credits earned.
- Station storage can be expanded from the Cargo & Storage page: up to eight permanent
  `+150` blocks per system, with the price rising for each block.
- Feature requests are closed automatically once triage adds `feature-request` and they
  enter the feature tracker; reopening one resumes discussion.
- Every non-feature report is now labelled `autofix` so the automated fixer is queued
  immediately, in addition to `auto-triaged` and `needs-triage`.
- The release workflow accepts an exact version and a `make_latest` flag, and weekly bumps
  can start a numbered series from a base version such as `0.4alpha`.

## 0.4alpha Ã¢â‚¬â€ alpha release

- Skill points can no longer be spent in the Sol starter system; train after discovering
  another system, with Jump Navigation I kept available to chart the first route. The
  **Skills** sidebar border now throbs gold while points are unspent.
- Asteroid ore patches are another 50% richer (`mining.patch_richness` 1.38 Ã¢â€ â€™ 2.07).
- The mission log shows live objective progress, such as `[200 / 400]`, instead of only the
  final target.
- The **mission log** is redesigned with a proper tab bar: **Objectives**, **Contracts** and
  **Story** pills count their active entries, the open tab is highlighted, and a slim footer
  carries reputation, skills, points and contract slots.
- Crash reports are hardened against failed view scripts: the factory floor falls back to
  the 2D grid instead of aborting the station, and the local system map skips entries
  without a draw position.
- Crash reports no longer create duplicate GitHub issues. A session is identified by its
  start time instead of its changing heartbeat, and a session whose process is still alive
  is not reported as a crash. The relay also keys issues by report id so a retried upload
  returns the existing issue.

## 0.3alpha10 Ã¢â‚¬â€ weekly release

Automated weekly build.

## 0.3alpha9 Ã¢â‚¬â€ weekly release

Automated weekly build.

## 0.3alpha8 Ã¢â‚¬â€ weekly release

Automated weekly build.

### Gameplay fixes

- Pirate kill bounties no longer count toward the "earn 400 credits from sales"
  objective. Market sales, limit orders, factory exports and NPC sales use their own
  `sales_credits` counter, so combat income cannot finish the objective.
- The Refine tab labels its actions **REFINE** and **REFINE ALL**; Fabricate keeps
  **BUILD** and **BUILD ALL**. The recipe **TRACK** control is now a high-contrast
  checkbox.
- NPC-run stations charge a credit refining or fabrication fee per run (8% of output
  value, minimum 1 cr, tunable via `economy.refine_fee` and `economy.fabricate_fee` in
  `data/balance.json`). Player outposts still craft for free. Industry rows show the
  fee, and batch sizes are capped by credits.
- Soda ash and sodium hydroxide are no longer purchased from the market. New
  tier 0 refinery recipes produce them from limestone, coal and water, keeping the
  Sol starter chain complete.
- The content validator now checks that every **tier 0 refinery recipe** is
  reachable from the starter system (Sol) using only starter ore, large asteroids
  and market purchases plus tier 0 refining. The current Sol recipe set passes.
- Asteroid ore levels are 50% richer (`mining.patch_richness` 0.92 Ã¢â€ â€™ 1.38).
- The **Star Map** now has **Galaxy** and **Local System** sub-tabs. The local view
  maps the current star, planets, stations, large asteroids, scanned asteroids with
  ore composition, unscanned asteroids and jump points Ã¢â‚¬â€ never ships.
- Factory-floor modules now show their name on mouse hover in both the 3D and 2D
  views, and on touch hold (0.45 s) on mobile.
- The station sidebar adds a white border around **Skills** whenever unspent skill
  points are available, and clears it once they are spent.
- Locked storylines are hidden from the mission log until they unlock; only the
  campaign and currently available/completed arcs are listed.
- Refining now supports **multistage chains**: if you hold the raw ore for the lower
  tiers, a higher-tier refine runs those steps automatically at 90% of the combined
  time and credit fee, returning any surplus intermediates (e.g. coal + hematite to
  steel). Direct inputs still take the normal direct path.
- The desktop/PC star map is 25% taller (600 px instead of 480 px); phone layouts
  keep the compact height.
- Station Storage and Cargo are now one **Cargo & Storage** page: both inventories,
  deposit/take controls, jettison, platform deliveries and pilot transfers together.
- Purchase costs raised to stretch Tier 0: market buys x1.6, hull licenses x1.8,
  ships and ship construction x1.6, modules x1.5, hull upgrades x1.5, skill point
  costs x1.5, blueprint research x1.75 credits and x1.5 points, and a research grant
  now costs 2,625 cr. All multipliers live under `economy` / `progression` in
  `data/balance.json`.

Release notes for Orebound. Older entries are kept for context; forward-looking plans live in [ROADMAP.md](ROADMAP.md).

### 0.3alpha7 crash reporting and in-game bug reports

Orebound can now capture crashes and file bug reports without leaving the game:

- **Automatic crash capture** Ã¢â‚¬â€ an unclean shutdown is detected on the next launch,
  the last heartbeat and debug-log tail are packed into a `[Crash]` GitHub issue,
  and duplicate sessions are deduplicated.
- **REPORT A BUG** on the title screen and in the pause menu Ã¢â‚¬â€ the dialog captures
  the current viewport, attaches a screenshot, tech info and the last 240 debug-log
  lines, and files a `[Bug]` issue.
- **Local queue first** Ã¢â‚¬â€ reports are written to `user://reports/pending/` before any
  network call and retried later.
- **Optional production reporting** Ã¢â‚¬â€ automatic crash upload defaults on for
  alpha/beta/rc builds and off for production. Options exposes **AUTO CRASH
  REPORTS** and **REPORT LOGS** on both menus.
- **Pluggable transport** Ã¢â‚¬â€ `OREBOUND_REPORT_ENDPOINT` for a relay (recommended for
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

- **Four roles** Ã¢â‚¬â€ general, combat, hauling and mining Ã¢â‚¬â€ each with **S, M, L and
  XL** hulls, for 16 data-driven hulls in `data/ships.json`.
- **Hull licenses** in `data/hull_licenses.json` gate purchase, selection and
  construction. Licenses are bought once, persist in saves, and require the
  matching pilot, command, logistics or mining skill.
- **Purchase or build** Ã¢â‚¬â€ licensed hulls can be bought with credits or built
  from fabricated components using per-hull `build_components` and
  `build_credits`.
- **Per-hull mounts** Ã¢â‚¬â€ weapon, shield, engine and utility capacity comes from
  each hull's `mounts` array, and module sizes are gated (an S hull cannot fit an
  M module). Switching hulls returns incompatible modules to storage.
- **Class bonuses** apply only to that hull's role, so combat hulls get weapon
  and accuracy bonuses while haulers get cargo and fuel efficiency.
- **Size-tiered refits** Ã¢â‚¬â€ upgrade lines are rated S/M/L/XL in
  `data/hull_upgrades.json`; S refits appear on S hulls, XL refits on XL hulls,
  with larger bonuses and costs at each size.
- **System availability** Ã¢â‚¬â€ core systems sell S/M hulls, while frontier systems
  sell L/XL hulls.
- **Capability-scaled piracy** Ã¢â‚¬â€ ambient spawn caps, double-spawn chance and
  pirate hull sizes scale with the player's current hull power, so capital ships
  draw L/XL packs instead of lone S raiders.
- **Momentum targeting** Ã¢â‚¬â€ every shot rolls against range and target speed.
  Fast, small targets are harder to hit, and long-range hits land with reduced
  impact. Misses draw a drifting shot and a `MISS` marker instead of silent
  instant damage.

**Self-critique:** hull progression is deliberately gated twice Ã¢â‚¬â€ license plus
skill/credits Ã¢â‚¬â€ so a new pilot cannot skip straight to a capital ship. The trade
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
25Ã¢â‚¬â€œ55 seconds up to eight, with a 40% chance of a double spawn. That made mining,
refining and the opening story steps a race against constant combat.

Spawn pressure is now data-driven in `data/balance.json` under `spawns`:

| Area | Initial cap | Ambient cadence | Active cap | Double chance |
| --- | ---: | ---: | ---: | ---: |
| Starter (Sol) | 1 | 90Ã¢â‚¬â€œ150s | 3 | 0% |
| Other core systems | 3 | 60Ã¢â‚¬â€œ100s | 5 | 20% |
| Frontier systems | 4 | 90Ã¢â‚¬â€œ180s | 6 | 0% |
| War fronts | Ã¢â‚¬â€ | 35Ã¢â‚¬â€œ60s | +3 over cap | Ã¢â‚¬â€ |

Sol also carries a `starter: true` flag in `data/systems.json`. The opening
combat chapter still has raiders, but they arrive at a pace that leaves room to
mine, refine and read the story. Bounty/clearance contracts remain a way to get
a dedicated fight immediately.

**Self-critique:** the starter cadence is deliberately conservative; a player who
rushes straight to the Ã¢â‚¬Å“destroy two raidersÃ¢â‚¬Â step may wait a couple of minutes
or take a bounty contract. The alternative Ã¢â‚¬â€ keeping a fast cadence and only
reducing the cap Ã¢â‚¬â€ still produced constant interruptions. Frontier and war
pressure is unchanged or only slightly softened so the dangerous systems still
feel dangerous. No economy, progression or combat-stat balance changed. See
[docs/rebalance_0.3alpha4.md](rebalance_0.3alpha4.md) for the full rationale.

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

- **Flight HUD** Ã¢â‚¬â€ the status card is now compact (ship, credits, hull, shield,
  cargo, fuel; property/heat/event prose removed). The mission log collapses to
  its header and expands on demand. The minimap moved to the top-right corner,
  below the collapsed log, clear of the flight path and thumb controls.
- **Popups** Ã¢â‚¬â€ toasts are bottom snackbars when docked and mid-lower banners in
  flight; the NPC hail sits in the lower-middle of the screen with larger
  ACCEPT/DECLINE buttons. Dialogue hides the flight chrome and adds a dim
  backdrop, so transmissions read as a modal instead of covering the top info.
- **Station UI** Ã¢â‚¬â€ the station is a full-safe-area window on phones/tablets with
  a larger title, credits and 44px navigation/action buttons. Page subtitles and
  desktop-only footer instructions are hidden. Recipe cards promote the produced
  item to a bright `OUTPUT Ã¢â€ â€™ Ã¢â‚¬Â¦` line, hide the CRAFT INPUTS link clutter, and use
  larger BUILD/ALL/TRACK controls. Market rows simplify price text and enlarge
  BUY buttons; contract cards drop the long description on small screens.
- **Review against mobile patterns** Ã¢â‚¬â€ persistent information is reduced to the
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

- **Analog movement stick** Ã¢â‚¬â€ vertical axis is thrust/brake and horizontal axis is
  turn, mirroring `W`/`S` + `A`/`D`. Push diagonally to thrust and turn at once.
  A single thumb therefore flies the ship without chorded d-pad presses. Turn
  uses the analog strength with a 16% dead-zone; thrust/brake engage past 28%.
- **Direct input path** Ã¢â‚¬â€ the stick is read in `_input` with an explicit finger
  index, not through `Control.gui_input`. This avoids the 0.1alpha routing
  failure and keeps the stick working even when a finger leaves the drawn base.
- **Native action buttons** Ã¢â‚¬â€ FIRE, MINE, SCAN, DOCK, AUTO and pause are
  `TouchScreenButton` nodes, which track multiple fingers and drive InputMap
  actions directly. Hit areas are 8% larger than the drawn circles.
- **Safe layout** Ã¢â‚¬â€ the stick base and action cluster sit inside the display safe
  area; AUTO is clear of the mission-log gutter and the news ticker is hidden
  while touch controls are visible.
- **Focus-loss safety** Ã¢â‚¬â€ held stick actions and buttons are released through
  `NOTIFICATION_PAUSED`, preventing a stuck thruster or FIRE after a phone call
  or app switch.
- **Real input tests** Ã¢â‚¬â€ the selftest pushes `InputEventScreenTouch` and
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
[docs/rebalance_0.1alpha.md](rebalance_0.1alpha.md).

---
[Back to README](../README.md)
