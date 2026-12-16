# Orebound

[![CI](https://github.com/cpyatescy-cmd/orebound/actions/workflows/ci.yml/badge.svg)](https://github.com/cpyatescy-cmd/orebound/actions/workflows/ci.yml)
[![Latest release](https://img.shields.io/github/v/release/cpyatescy-cmd/orebound?include_prereleases&label=release)](https://github.com/cpyatescy-cmd/orebound/releases)
[![Godot](https://img.shields.io/badge/Godot-4.8-478cbf?logo=godotengine&logoColor=white)](https://godotengine.org)
[![Platforms](https://img.shields.io/badge/platforms-Windows%20%7C%20Linux-lightgrey)](https://github.com/cpyatescy-cmd/orebound/releases)

**Mine. Refine. Build. Fly.** A top-down space mining and factory sandbox built with Godot 4.

![Orebound flight view](docs/preview_space.png)

Orebound gives you a survey ship, a real industrial chemistry chain, and a frontier that reacts
to what you build. Cut ore out of asteroids, refine it through blast furnaces, Bayer and
HallÃ¢â‚¬â€œHÃƒÂ©roult aluminium, Kroll titanium and Czochralski silicon, then turn components into
ships, outposts, mining platforms and a working factory floor.

The game is a public alpha. It is playable, tested and released nightly and weekly, but systems are still
being tuned and the story is still growing.

## What you can do

- **Mine and survey** asteroids with a scanning view, ore patches, volatile rocks and remote
  mining platforms.
- **Fly in true 3D** by default, with the original 2D presentation still selectable from the
  VIEW toggle in Options or the pause menu (`--flight3d` forces 3D on startup).
- **Hear FMOD audio** on desktop: positional weapons, looping engines and mining beams, station
  ambience, and explore/combat music. The procedural synthesizer remains the fallback.
- **Refine real materials** with process-annotated recipes, timed jobs and tiered components.
- **Build a factory** with conveyors, refineries, fabricators, power, storage, defenses, belt
  splitters and visible cargo.
- **Found planetary colonies** that extract ore over time, and upgrade them through three
  tiers.
- **Command a fleet** with escort formations and screen/attack/hold standing orders.
- **Found an NPC corporation** and recruit named fighter and mining pilots with their own
  levels, combat styles, personalities, salary floors, morale and pay demands. Assign spare
  hangar hulls, cycle escorts to protect miners, and defend or lose hulls to pirate ambushes
  for good.
- **Plot multi-jump routes** and let the autopilot warp through each waypoint with a spool-up,
  streak tunnel and a final top-speed run that drops you 3000 units short of the hub.
- **Run a living economy** with five faction territories, events, price pressure, territory
  sales taxes shown as separate lines, limit orders, smuggling and station needs.
- **Explore the frontier** for fixed, depth-scaled wreck fields, rich ore caches and abandoned
  stations among ordinary anomalies, and trade at Rustjaw or Hollow pirate outposts.
- **Open Cargo & Storage anywhere at a station** on desktop in a movable, resizable window
  with grid/list views, procedural item icons, tooltips and drag-drop transfers; mobile keeps
  the inline layout.
- **Build a player corporation** with a shared bank and chat, post escrowed player contracts,
  trade securely through the host ledger, and contest system influence.
- **Fly 16 individually modelled hulls** across general, combat, hauling and mining classes in
  S/M/L/XL sizes, with licenses, construction and size-gated refits. Pirate, faction patrol and
  escort, civilian, logistics, station, outpost, platform, jump-gate, anomaly, cargo-pod,
  beacon, buoy and debris models populate the 3D flight catalog alongside six asteroid families.
- **Fight or run** with shields, momentum-based targeting, pirate packs that scale to your hull,
  escorts, officers and bounty contracts.
- **Follow the story** through the First Light introduction and three interlocking arcs.
- **Play together** in co-op or versus, or run a headless dedicated server. Joining prompts for
  a unique callsign and pilot portrait, and kicked pilots return to the main menu.
- **Monitor and administer** the server from a live browser dashboard with players, stats,
  debug-log tail and admin commands.

## Gallery

| Flight | Mining |
| --- | --- |
| ![Flight](docs/preview_space.png) | ![Mining](docs/preview_mining.png) |

| Station | Shipyard |
| --- | --- |
| ![Station](docs/preview_station.png) | ![Shipyard](docs/preview_shipyard.png) |

| Factory floor | Story |
| --- | --- |
| ![Factory](docs/preview_factory.png) | ![Story](docs/preview_story.png) |

## Quick start

### Play a release

Download the latest Windows or Linux asset from
[Releases](https://github.com/cpyatescy-cmd/orebound/releases).

### Run from source

Requires **Godot 4.8**.

```powershell
git clone https://github.com/cpyatescy-cmd/orebound.git
cd orebound
.\play.ps1                 # play
.\play.ps1 -Headless -Test # run the suite
.\play.ps1 -Editor         # open the editor
```

On Linux or macOS, run Godot directly with `godot --path .`, or use PowerShell if installed.
The graphics-phase1 3D track targets desktop only; Android and mobile export were dropped.

## Controls

| Input | Action |
| --- | --- |
| `W` / `S` | Thrust / retro-brake |
| `A` / `D` | Rotate |
| `E` | Open the mining view for a nearby asteroid |
| `R` | Scan nearby asteroids from range, signals, anomalies or cargo |
| `Space` | Fire at the nearest hostile in range |
| Mouse wheel | Zoom the 3D flight and mining cameras; at max flight zoom-out it opens the local system map |
| `M` | Open or close the paused local system map (shows current ship cargo) |
| Right-click drag | Rotate the 3D flight camera, or rotate the asteroid in the 3D mining view |
| `F` | Dock at a station |
| `J` | Jump from a portal (direct with a Star Map destination, otherwise choose a system) |
| `B` | Deploy an outpost kit or anchor a mining platform |
| `P` | Toggle autopilot (needs an Autopilot Core) |
| `F5` / `F9` | Save / load |
| `Esc` | Open the in-game menu (also while docked) |
| `T` | Sector chat in multiplayer |
| Gamepad | Left stick turns, triggers/A thrust, B brake, X mine, Y dock, LB scan, RB fire, D-pad up jump |
| Touch | Left stick moves, right thumb FIRE/MINE/SCAN/DOCK/JUMP/AUTO, top-centre pause |

## Documentation

| Start here | What it covers |
| --- | --- |
| [docs/README.md](docs/README.md) | Full documentation index |
| [docs/GAMEPLAY.md](docs/GAMEPLAY.md) | Mining, refining, economy, ships, contracts, combat, story, factory and exploration |
| [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md) | Project layout, save paths, local data API, tests and extending the game |
| [docs/ROADMAP.md](docs/ROADMAP.md) | Pacing targets, reference-game comparison and current scope |
| [docs/CHANGELOG.md](docs/CHANGELOG.md) | Release notes |
| [docs/MULTIPLAYER.md](docs/MULTIPLAYER.md) | Co-op/versus, the dedicated server, data mods and platform planning |
| [docs/REPORTING.md](docs/REPORTING.md) | In-game bug reports, crash capture and upload transports |
| [docs/AUTOMATION.md](docs/AUTOMATION.md) | Anonymous report relay, issue triage, autofix, daily feature email and nightly/weekly releases |
| [audio/fmod/README.md](audio/fmod/README.md) | FMOD project, event map, bank build and licensing |
| [docs/THIRD_PARTY.md](docs/THIRD_PARTY.md) | FMOD, Godot and asset attribution |
| [docs/PIXEL_ART_INVESTIGATION.md](docs/PIXEL_ART_INVESTIGATION.md) | Options for generated pixel-art ships, stations and asteroids |

## Project status

Orebound is a public alpha at **0.4alpha9** on the graphics-phase1 3D track.

- The headless suite currently runs **1198 checks with 0 failures**.
- CI runs on every push and pull request.
- A nightly prerelease builds Windows and Linux.
- A weekly versioned release bumps the alpha number and publishes the desktop set.
- A daily feature digest is posted to a GitHub digest issue and emailed to the owner.
- The repository is public and accepts anonymous crash and bug reports through the in-game
  reporter and the public relay.

## Reporting and contributing

- Use **REPORT A BUG** on the title screen or in the pause menu. It attaches tech info, the
  debug-log tail and a screenshot.
- Automatic crash capture files a report after an unclean shutdown.
- Open a GitHub issue for feature requests or design discussion.
- New bugs are triaged and the scheduled sweep attempts a fix. If it cannot pass the suite,
  the issue stays open with `needs-manual`.
- Explicit feature requests are checked against the codebase, added to the
  [feature tracker](docs/FEATURE_REQUESTS.md), and closed.
- Automated fixes use the GitHub Copilot CLI with `copilot-requests: write` by default;
  if Copilot is unavailable, reports are labelled for manual review. An external
  OpenAI-compatible provider can be selected with `AUTOFIX_PROVIDER=api` and
  `AUTOFIX_API_KEY`.
- Run `.\play.ps1 -Headless -Test` before sending a code change.
- Keep content data-driven and use stable string IDs.

See [docs/REPORTING.md](docs/REPORTING.md) and [docs/AUTOMATION.md](docs/AUTOMATION.md) for the
public relay and the safety gates around automated fixes.

## Project layout

```text
project.godot          Godot project, autoloads and window settings
scenes/main.tscn       Single root scene; the world is built in code
scripts/autoloads/     DB, Game, Net, DebugLog, Reports and audio/locale services
scripts/world/         Flight, asteroids, stations, combat, story and world building
scripts/ui/            HUD, station, factory, star map, touch and mining views
scripts/services/      Save, contract, economy, exploration and outfitting services
data/                  Items, recipes, ships, skills, systems, balance and reporting config
docs/                  Gameplay, development, graphics, reporting and roadmap documentation
.github/workflows/     CI, issue triage, autofix, feature email and nightly/weekly releases
tools/report_relay/    Cloudflare Worker for anonymous client reports
```

The full tree, save locations and extension points are in
[docs/DEVELOPMENT.md](docs/DEVELOPMENT.md).

## Credits

Design and code for this project. Built with [Godot Engine 4.8](https://godotengine.org)
(MIT licence).
