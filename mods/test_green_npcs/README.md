# Test: Green NPC Ships

A server-only test mod that forces every NPC ship color to green.

- `server_only: true` means it loads only when the game is started as a dedicated
  server with `--server`.
- Normal single-player and player-hosted LAN games ignore it.
- It overrides the `npc_ship_color` balance key with `#4dffa0`.

## Use

```powershell
.\play.ps1 -Server -Mode coop -Port 8790
```

The server log and `/api/mods` should list `test_green_npcs`.

To disable it, set `"enabled": false` in `mod.json`, or remove this folder from
`res://mods` / `user://mods`.

Clients joining a modded server must have the same mod content hash; copy this
folder to the client's `user://mods` directory if needed.
