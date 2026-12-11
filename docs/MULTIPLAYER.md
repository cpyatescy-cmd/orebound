# Multiplayer, mods and platform planning

## Multiplayer and the dedicated server

Multiplayer is a direct host/client scaffold designed for up to eight players. The host generates an `OB1-...` invite code that encodes the LAN address, port and session token, and **copies it to the clipboard automatically** when you press HOST SESSION. There is no co-op/versus split: every session is the same shared galaxy, and player-vs-player damage is governed by the current system's tier. Tier 0-1 space is protected; PVP is only allowed from tier 2 outward. Remote player ships are highlighted red in PVP systems. Joining an invite opens a **pilot prompt** for a callsign and portrait. Callsigns are unique
on the server (case-insensitive), and the host allows one player per machine/connection. The
dedicated server itself is not counted as a player; the server machine may still run one local
client. A pilot kicked by an admin is returned to the main menu. Clients joining a session stop
their local market/API web server; only the host or dedicated server serves the dashboard.

```powershell
# host from the main menu, or run a dedicated headless server
.\play.ps1 -Server -Port 8790 -Seed 12345

# append structured INFO/NET/ADMIN lines to a file
.\play.ps1 -Server -LogFile "C:\logs\orebound.log"

# connect to the running admin console from another terminal
.\play.ps1 -Admin

# stop the running server cleanly from another terminal
.\play.ps1 -Stop

# admin commands: help | status | players | mods | content | log | pvp
#                 spawn ship <kind> [tier] | spawn station [tier] [name]
#                 spawn pod <item|credits> <amount> [credits]
#                 give <item|credits> <n> | append "peer <id>" to target a pilot
#                 seed <n> | kick <peer> | say <text> | save | stop
```

The dedicated server prints its invite code, admin console address, data-API URL and log path, and
exposes snapshots at `/api/server`, `/api/players`, `/api/mods`, `/api/content`, `/api/orders` and `/api/chat`.
The admin console is a localhost TCP console on port `8788`; `-Admin` gives you a terminal client,
or connect with `nc 127.0.0.1 8788` / Telnet. Server logging defaults to
`user://logs/server.log`; `-LogFile` overrides the path, and `-Admin -Command status` runs a single
command and exits.

Stop the server cleanly with `.\play.ps1 -Stop` (or `.\play.bat -Stop`), the `STOP` button/command
on the dashboard, or by typing `stop` in the admin console. Ctrl-C force-terminates the process
instead of running the normal shutdown path, so Godot may print harmless engine diagnostics such
as `BUG: Unreferenced static string to 0: _net_id` or `Physics2DConstraintSolveIslands`. Those
messages come from Godot's C++ static teardown, not from game code. The launcher filters those two
known shutdown lines from the console; run the engine binary directly if you need the raw output.

The server also prints a live dashboard URL of the form
`http://127.0.0.1:8787/server.html?token=<admin-token>`. The page shows the player list, session,
uptime, seed, ledger totals, a streaming debug-log tail and an admin console for the same
commands as the TCP console (`status`, `players`, `mods`, `content`, `pvp`, `seed`, `kick`,
`say`, `save`, `stop`). The admin tab also has spawn/grant controls for a game-hosted session:
spawn pirate/patrol/escort/trader/miner/fabricator ships, hub/commerce/mining/outpost stations,
cargo pods carrying materials and credits, and direct item/credit grants. Spawns and grants target
the host's live world when one exists, otherwise the first connected client; append `peer <id>` or
use the dashboard **TARGET PILOT** selector to pick a specific pilot. A dedicated server routes
the request to that pilot's local world, which is where the spawned entity appears. Dashboard reads
are open on localhost; command mutations require the token through `POST /api/admin/command` with
an `X-Admin-Token` header.

The dashboard renders every read feed graphically: markets with per-system price, spread,
stock and pressure bars; factories with power, health, module grids and production charts;
order books with depth bars; player credit/score bars; chat and leaderboard; galaxy tiers and
PVP zones; mod cards; and content-count charts. Raw JSON remains available on the **SERVER JSON**
tab.

The **MODS** tab can activate a runtime server mod by browsing to a `.mod.json` package.
Activation applies its balance patch live; connected pilots receive a notification and
automatically reconnect with the new content hash. Pilots joining later receive the runtime
patch during the handshake. Active runtime mods have a **DEACTIVATE** button, which restores
the base content hash and reconnects everyone again. Bundled packages include
`test_green_npcs.mod.json`, `support_repair.mod.json` (repairs nearby friendly NPCs for credits)
and `t0_platforms.mod.json` (allows factories, claims and platforms in tier-0 systems).

In flight, press `T` to open sector chat. The host relays sanitised messages to every peer.
`/who`, `/leaderboard`, `/w <pilot> <text>` and `/me <action>` cover roster, scores, direct
messages and emotes. The Fleet tab shows the same online roster and leaderboard while docked.
Sector chat remains visible while docked, either expanded or minimised, and `T` still opens the
input. Admin broadcasts are labelled `[Server-Admin]`.

## Server-authoritative social ledger

Corporations, player-posted contracts and secure pilot trade run through a host-owned ledger.
The **Ledger** tab shows **LOCAL**, **SERVER** or **CLIENT** mode. Single-player still uses the
local ledger; a host or dedicated server owns the authoritative copy and clients submit requests
over the existing RPC channel.

- Corporations support tags, invites, roles, a shared credit bank and corporation chat.
- Player supply contracts escrow the reward and clear cargo/reward on delivery.
- Secure trade escrows the buyer's credits and the seller's cargo, then swaps atomically.
- A shared order book holds escrowed buy/sell orders and matches crossing orders on the host.
- Corporations can fortify systems; the highest influence controls the system and grants its
  members a jump discount.

The host ledger prevents escrow double-spends, but clients still report their own cargo and
credit totals, so this is a trusted-LAN session model rather than a full anti-cheat layer. A
dedicated server writes the ledger to `user://orebound_server_ledger.json`; a player host keeps
it in the normal save.

## Data mods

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

## Account, cloud and Steam planning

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

---
[Back to README](../README.md)
