# Test: Green NPC Ships

This is a runtime server mod package, not an auto-loaded folder mod.

1. Start a dedicated server:

   ```powershell
   .\play.ps1 -Server -Mode coop -Port 8790
   ```

2. Open the printed dashboard URL:

   ```text
   http://127.0.0.1:8787/server.html?token=<admin-token>
   ```

3. Open the **MODS** tab, browse to `mods/test_green_npcs.mod.json`, and click
   **ACTIVATE MOD**.

The server applies the balance patch immediately. Connected pilots are notified
and automatically reconnect with the updated content hash so their NPCs also turn
green. New pilots receive the runtime mod during the join handshake.

The mod is not active on a fresh server start; it must be activated from the
dashboard each time.
