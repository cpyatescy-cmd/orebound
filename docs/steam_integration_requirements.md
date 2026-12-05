# Steam Integration and Store Listing Requirements

Status: requirements review, not implemented.

## 1. Current state

Orebound is a Godot 4.7 project with:

- `project.godot` targeting the **GL Compatibility** renderer.
- A single-window desktop build; Windows is the current development target.
- A local JSON save at `user://orebound_save.json`.
- No Steamworks SDK, GodotSteam addon, achievements, stats, Steam Cloud, lobby or workshop code.
- A host-authoritative ENet multiplayer scaffold and a headless dedicated server.
- A content hash and data validator suitable for rejecting mod-mismatched multiplayer peers.
- No store page, capsules, trailer, legal pages or release pipeline.

Steam integration is a distribution and platform feature, not just an API call. The work breaks into
business onboarding, store assets, build/export, runtime integration, achievements, cloud saves and
release operations.

## 2. Business and account prerequisites

1. **Steamworks partner account** with legal identity, address and contact details.
2. **Steamworks Subscriber Agreement** and any required tax forms.
3. **Banking and tax verification** (can take days to weeks).
4. **Steam Direct fee**: currently 100 USD per product, non-refundable but recoupable after the
   product reaches 1,000 USD in Adjusted Gross Revenue. Confirm current terms in Steamworks.
5. **App ID** and at least one package/depot.
6. **Store page** approved before release.
7. **Build review** passed before release.
8. **Release timing**: Steamworks has imposed an initial waiting period after the app fee
   (documentation has varied between 21 and 30 days), and a public Coming Soon page must be live for
   at least two weeks before release. Plan for 30 days and confirm the current clock in Steamworks.
9. **Revenue share**: Steam's standard cut is 30%, with tiered reductions at high revenue.
10. **Age rating** through the applicable IARC questionnaire.
11. **Privacy policy**, EULA and support contact.
12. **Content survey**, including disclosure of generative-AI content if applicable.

Realistic calendar estimate for a finished build: 4-6 weeks of onboarding, store-page review and
build review, plus any wishlist/marketing period. Do not schedule a launch date before the app fee
clock and Coming Soon window are understood.

## 3. Store listing requirements

### Capsule and library assets

Steam requires multiple sizes and formats. Typical current set:

| Asset | Size |
| --- | --- |
| Header capsule | 920 x 430 |
| Small capsule | 462 x 174 |
| Main capsule | 1232 x 706 |
| Vertical capsule | 748 x 896 |
| Library capsule | 600 x 900 |
| Library hero | 3840 x 1240 |
| Library logo | transparent PNG |
| Library header | 920 x 430 |
| Shortcut icon | 256 x 256 |
| App icon | 184 x 184 |

Confirm exact sizes and safe areas in Steamworks before commissioning art.

### Store page content

- At least five gameplay screenshots at 1920 x 1080 or larger; gameplay only, no concept art.
- A gameplay trailer (ideally gameplay first) that matches the shipped build.
- Short description and an **About This Game** section.
- Feature list: mining, refining, factories, markets, contracts, multiplayer, controller, cloud,
  achievements.
- Tags and genres.
- Supported languages (currently English/Spanish UI; generated strings remain English).
- Windows system requirements and, if shipped, macOS/Linux requirements.
- Controller support and Steam Deck compatibility statement.
- Multiplayer/co-op/PvP labels and online requirements.
- Achievements count and cloud-save support.
- Privacy policy, EULA, support URL and community links.
- Content descriptors, mature content and AI disclosure.
- Pricing, regional pricing and launch discount plan.

### Listing accuracy

Every screenshot, trailer scene and feature claim must exist in the build. Valve review rejects
pages that show features, scenes or platforms that are not in the submitted build.

## 4. Runtime integration

### SDK choice

Use **GodotSteam** (GDExtension) or another maintained Steamworks wrapper that matches Godot 4.7.
GodotSteam is community-maintained; pin a known-good version, review its license, keep the
Steamworks SDK redistributables current, and retain a no-Steam fallback in case the extension fails
to load.
Requirements:

- Match the Godot version and platform architecture.
- Include the Steamworks redistributable and `steam_api64.dll` where required.
- Keep `steam_appid.txt` for local development only; do not ship it in the release build.
- Initialize Steam early in startup and handle failure gracefully.
- Run `Steam.run_callbacks()` every frame (or enable the supported automatic callback setting).
- Do not make the game unlaunchable when Steam is unavailable; support offline/local mode.

### Steam features by priority

| Feature | Priority | Notes |
| --- | --- | --- |
| Overlay and basic init | P0 | Required for a normal Steam build |
| Achievements | P0 | High visibility, low runtime risk |
| Stats | P0/P1 | Support achievement thresholds and telemetry-free progression |
| Steam Cloud | P1 | Best first cloud-save option for a Steam-first release |
| Rich presence | P2 | Optional flavour |
| Steam Input / controller | P1 | Current gamepad support should be validated through Steam Input |
| Steam Lobbies / P2P | P2 | Current ENet host/client works; Steam networking is optional |
| Leaderboards | P2 | Only if competitive scoring is meaningful |
| Workshop / UGC | P2 | Mods are currently data-only local folders |
| Microtransactions / inventory | Out of scope | No monetisation design yet |
| VAC / anti-cheat | Out of scope | No competitive authority yet |

### Steam identity and auth

- Use `Steam.getAuthSessionTicket()` (or the current API) and validate the ticket on a trusted
  backend with the Steam Web API `AuthenticateUserTicket`; do not trust a client-supplied SteamID.
- Steam OpenID is appropriate for web login; the game client should use an auth ticket for backend
  sessions.
- Store the resulting profile session, not the raw ticket.
- Handle offline mode, family sharing and account switching explicitly.
- Link the Steam identity to the local profile described in `docs/account_linking_requirements.md`.

### Steam Deck

- Test with Proton on a clean Deck.
- Verify 1280x800 and 1920x1080 UI scale, controller navigation, suspend/resume, cloud sync and
  performance.
- Declare compatibility honestly; do not claim "Verified" before testing.

## 5. Achievements and stats

### Design requirements

- Achievements must be:
  - defined in Steamworks and published before testing,
  - stable API names such as `ACH_FIRST_ORE`,
  - triggered from one central achievement manager, not scattered through gameplay code,
  - idempotent and safe to retry,
  - available offline with a local queue and later sync,
  - independent of mods or cheats for competitive claims,
  - free of economy rewards that could be farmed.
- Stats should be monotonic counters where possible (ore mined, credits earned, systems visited,
  contracts completed, anomalies scanned, factories built).
- Achievement names, descriptions and icons are store-facing content and need localisation planning.
- Hidden achievements should be used sparingly; avoid spoiling the campaign.

### Proposed first achievement set

| API name | Trigger | Hidden |
| --- | --- | --- |
| `ACH_FIRST_ORE` | Mine the first asteroid | No |
| `ACH_FIRST_REFINE` | Complete the first refine job | No |
| `ACH_FIRST_FABRICATE` | Complete the first fabrication job | No |
| `ACH_FIRST_CONTRACT` | Turn in the first contract | No |
| `ACH_FIRST_OUTPOST` | Deploy the first outpost | No |
| `ACH_FIRST_JUMP` | Jump to a second system | No |
| `ACH_FIRST_PLATFORM` | Anchor the first mining platform | No |
| `ACH_FACTORY_ONLINE` | Power a factory floor | No |
| `ACH_FLEET` | Hire an officer and commission an escort | No |
| `ACH_ANOMALY` | Resolve the first anomaly | No |
| `ACH_SMUGGLER` | Complete a black-market sale | Yes |
| `ACH_DEEP_SPACE` | Reach a generated deep-space system | No |
| `ACH_CAMPAIGN` | Complete the narrative campaign | No |
| `ACH_SOVEREIGN` | Own the Sovereign flagship | No |
| `ACH_NO_CLAIM` | Reach 100,000 credits earned | No |
| `ACH_FULL_FLOOR` | Fill a maximum-size factory floor | No |

Final names, icons and thresholds must be approved in the Steamworks achievement schema.

### Runtime flow

1. Define achievements in Steamworks and publish the schema.
2. Load a local achievement registry from JSON (platform-neutral).
3. On a gameplay condition, mark the achievement locally and enqueue a Steam sync.
4. Call `Steam.setAchievement(name)`, then `Steam.storeStats()`/the equivalent store call.
5. Retry failed stores on reconnect or next launch.
6. Keep a local copy so a player does not lose the unlock if Steam is offline.
7. Provide a developer/test app and a reset path for QA.

Do not call Steam achievement APIs directly from unrelated gameplay code. One manager makes it
possible to support GOG/Epic/console achievements later.

## 6. Steam Cloud and profiles

Steam Cloud is the lowest-cost cloud option for a Steam-first release:

- Decide between Auto-Cloud path mapping and the Steam Cloud API.
- Sync per-profile save slots, not one global run file.
- Keep a local backup and a cloud revision.
- Handle conflicts explicitly; never silently overwrite a newer save.
- Test with two machines and two Steam accounts.
- Respect quotas and file-count limits.
- Exclude caches, shader caches and generated screenshots.
- Include the content hash and mod list in save metadata.
- If a custom account backend is added later, Steam can be one linked identity alongside OAuth
  providers; see `docs/account_linking_requirements.md`.

## 7. Build and release pipeline

### Export

- Add a Windows x86_64 export preset; verify embedded PCK settings.
- Export from a clean build environment.
- Test the exported executable, not only the editor.
- Include required DLLs and data files.
- Remove development-only `steam_appid.txt` and debug flags.
- Add an application icon, version metadata and legal notices.
- Consider code signing for Windows reputation.
- Keep a reproducible version string in the UI and save metadata.

### SteamPipe

- Create depots for the game build and any required redistributables.
- Upload with `steamcmd`/SteamPipe.
- Set a default branch and optional beta branches.
- Test a clean install from Steam on a machine without the Godot editor.
- Verify launch options, working directory and save paths.
- Keep builds immutable; ship fixes as new builds, not overwritten depots if possible.

### Release checklist

- Store page approved.
- Build review passed.
- Coming Soon page live for at least two weeks.
- App fee waiting period satisfied.
- Pricing and regional packages configured.
- Age rating complete.
- Privacy/EULA/support links live.
- Achievements published and tested.
- Cloud saves tested.
- Controller and Steam Deck checked.
- Multiplayer tested from two Steam accounts.
- Press/creator keys and launch announcement ready.
- Rollback plan for a bad build.

## 8. Compliance and policy

- Steamworks terms, privacy policy and content rules apply.
- Do not manipulate reviews or wishlists.
- Disclose AI-generated content in the content survey where required.
- Do not advertise platforms or features that are not shipped.
- Keep achievements and stats consistent with the advertised game.
- If telemetry is added, disclose it and provide consent where required.
- If user-generated content/workshop is added later, add moderation, reporting and DMCA processes.

## 9. Code impact

- New `scripts/services/steam_service.gd`: initialization, callback pump, availability flag,
  overlay, rich presence and safe no-Steam fallback.
- New `scripts/services/achievement_service.gd`: local registry, trigger checks, offline queue,
  Steam sync and reset/test helpers.
- `project.godot`: platform feature flags and optional GodotSteam autoload.
- `export_presets.cfg`: Windows x86_64 preset with the Steamworks redistributable and correct
  PCK/embedded-PCK settings.
- `scripts/world/main.gd`: Steam initialization status, achievements panel and cloud-save prompt.
- `scripts/autoloads/game.gd`: save metadata (`game_version`, `content_hash`, `mod_list`) and
  profile-aware cloud paths.
- `scripts/autoloads/net.gd`: optional Steam identity/lobby backend while retaining the existing
  ENet host/client path.
- `data/achievements.json`: platform-neutral achievement definitions used by the local manager.
- `steam_appid.txt`: development only; excluded from release builds.
- Store assets and legal pages live outside the repository or under `docs/store/` with a release
  checklist.

## 10. Acceptance criteria

- The game launches from Steam with the overlay available.
- It still runs in offline/local mode without Steam.
- The store page passes review with accurate assets and claims.
- A clean Steam install can start a new game, save, quit and continue.
- Achievements unlock on a test app and survive offline play/retry.
- Steam Cloud syncs a save between two machines with explicit conflict handling.
- Controller navigation works through the main menu, station tabs and flight.
- The build runs on Steam Deck at a playable frame rate.
- Release timing, pricing, tax and rating requirements are complete before launch.

## 11. Open decisions

- Windows only at launch, or Windows/Linux/Steam Deck?
- Steam Cloud only, or a custom cross-platform account backend too?
- Which achievements are visible vs hidden?
- Is multiplayer a launch feature on the store page?
- Will mods/workshop be supported at launch?
- Is there any paid DLC or microtransaction plan?
- Who owns the Steamworks partner account and release process?
- What is the launch marketing/wishlist window?
