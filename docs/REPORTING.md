# Crash reports and bug reports

Orebound ships a reporting service (`scripts/autoloads/report_service.gd`, autoload name
`Reports`) with two entry points:

1. **Automatic crash capture** on the launch after an unclean shutdown.
2. **REPORT A BUG** on the title screen and in the in-game **MAIN MENU**.

Both paths build a Markdown issue body, queue the report locally, then try to upload it.

## What is collected

| Field | Source |
| --- | --- |
| Version and channel | `project.godot` / `Game.VERSION` (`alpha`, `beta`, `rc`, `production`) |
| Platform | Android, iOS, Linux, macOS or Windows |
| OS and build | `OS.get_name()`, `OS.get_version()` |
| CPU / cores / RAM | `OS.get_processor_name()`, `OS.get_processor_count()`, `OS.get_memory_info()` |
| GPU / vendor | `RenderingServer.get_video_adapter_name/vendor()` |
| Renderer / display / locale | Project setting, `DisplayServer`, `OS.get_locale()` |
| Session state | Scene/system, ship, credits, hull, fuel, cargo, active contracts, net mode, players |
| Mod names | Loaded mod list |
| Debug log | Last 240 lines of `user://logs/orebound_debug.log` |
| Screenshot | Manual reports only: the current viewport, resized to 1280×720 JPEG |

No save file, account token, username, e-mail address or hardware serial is collected. Log
lines can contain player-chosen callsigns from multiplayer sessions; `REPORT LOGS` can be
turned off before submitting a manual report.

## Automatic crash capture

`DebugLog` writes a heartbeat every two seconds to `user://logs/orebound_session.json`,
records its process id, and marks the file clean on normal exit. On the next launch,
`Reports` reads the previous session from `DebugLog.previous_session`. If it is not marked
clean:

- a session whose recorded process is still alive is ignored, so launching a second copy
  does not report the running game as a crash;
- a `[Crash] <version> // <platform> on <system> // <ship>` report is built, including the
  last heartbeat state and the debug-log tail;
- the stable session start time is hashed and recorded in
  `user://reports/seen_sessions.json` so a session is filed only once, even though its
  heartbeat keeps changing;
- the report is written to `user://reports/pending/<id>.json` and uploaded if a transport is
  configured.

`Reports` retries pending reports at startup and every 60 seconds, up to five attempts per
report. The relay also remembers each report id for a week, so a retried upload returns the
existing issue instead of creating a duplicate.

## Manual bug and feature reports

The dialog has a **Bug report / Feature request** dropdown (bug is selected by default).
It captures the viewport when it opens (before the dialog itself is drawn), then adds:

- the text typed by the player;
- the tech-info table and session snapshot;
- the last 240 log lines when **Attach debug log** is on;
- the screenshot when **Attach screenshot** is on.

A feature request is filed with a `[Feature]` title and the `feature-request` label; a bug
report keeps a `[Bug]` title.

On success the report is submitted and the dialog closes back to the menu. When no transport
is available the report is queued and the game opens the prefilled GitHub `issues/new` URL
automatically. If the browser cannot be opened, an **OPEN GITHUB ISSUE** button remains.
Very long bodies are truncated for that URL.

## Transports

The service tries the following in order.

### 1. Relay endpoint (recommended for distributed builds)

Set `endpoint` in `data/reporting.json` or in `user://orebound_reporting.json`, or set the
`OREBOUND_REPORT_ENDPOINT` environment variable.

A ready-to-deploy relay lives in
[`tools/report_relay`](../tools/report_relay/README.md). It is a Cloudflare Worker that
holds the GitHub token, uploads screenshots to the `crash-reports` branch and creates the
issue. This is what makes anonymous reports possible in the public repository.

The reporter sends `POST <endpoint>` with:

```json
{
  "repository": "cpyatescy-cmd/orebound",
  "title": "[Bug] ...",
  "body": "Markdown issue body",
  "labels": [],
  "report": { "id": "...", "kind": "bug", "context": {}, "session": {} },
  "screenshot_name": "bug_20261206_120000.jpg",
  "screenshot_base64": "...."
}
```

The relay should create the GitHub issue and reply with JSON containing `html_url` (or `url`).
This keeps the GitHub credential on the relay, never in the game binary.

### 2. Direct GitHub token

Set `OREBOUND_GITHUB_TOKEN` or `GITHUB_TOKEN` in the environment. A token stored in
`user://orebound_reporting.json` under `github_token` is also accepted, but environment
variables are safer.

Permissions needed for a fine-grained token:

- **Issues: read and write** to create issues;
- **Contents: read and write** to create the `crash-reports` branch and upload screenshots.

The token is read at runtime. It is never written into a build, a save or a report.

### 3. GitHub CLI

If `gh` is installed (or at `C:/Program Files/GitHub CLI/gh.exe`) and authenticated, the
reporter uses `gh issue create` and `gh api` from a worker thread. This is the path used on
the developer's Windows machine without shipping a token.

### 4. Local queue

With no transport the report remains in `user://reports/pending/`. Automatic reports are
retried later; manual reports show the prefilled GitHub URL.

## Configuration

`data/reporting.json` holds defaults:

```json
{
  "repository": "cpyatescy-cmd/orebound",
  "branch": "crash-reports",
  "endpoint": "",
  "labels": [],
  "auto_crash_prerelease": true,
  "auto_crash_production": false,
  "include_logs": true
}
```

Player overrides are stored in `user://orebound_reporting.json`:

- `auto_crash` — on/off;
- `include_logs` — on/off;
- optional `endpoint`, `repository`, `labels`, `github_token`.

The Options panel exposes **AUTO CRASH REPORTS** and **REPORT LOGS** on both the title screen
and the in-game menu.

## Production policy

Automatic capture defaults on for versions containing `alpha`, `beta` or `rc`, and off for
production. The switch is a player preference, so production users can opt in and prerelease
users can opt out. Manual reporting is never disabled.

## Files

| Path | Purpose |
| --- | --- |
| `user://logs/orebound_debug.log` | Engine/debug log used for crash diagnosis |
| `user://logs/orebound_session.json` | Two-second heartbeat and last-known state |
| `user://reports/pending/*.json` | Queued reports waiting for upload |
| `user://reports/seen_sessions.json` | Crash deduplication ledger |
| `user://reports/*.jpg` | Manual-report screenshots |
| `user://orebound_reporting.json` | Player reporting preferences |

## Testing

The headless suite exercises report titles, issue-body generation, tech-info/session blocks,
screenshot capture, the local queue, queue cleanup, prerelease detection, the auto-crash
toggle, stable crash-session identity, live-process suppression and the in-game report
dialog. It never performs a network request or opens a real issue:

```powershell
.\play.ps1 -Headless -Test
```
