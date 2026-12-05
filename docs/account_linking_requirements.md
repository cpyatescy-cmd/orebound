# Save/Profile and Social Account Linking Requirements

Status: requirements review, not implemented.

## 1. Current save/profile state

Orebound is currently local-first and single-profile:

- One run save at `user://orebound_save.json`.
- One manual clone backup at `user://orebound_clone_backup.json`.
- `Game.to_dict()` / `Game.from_dict()` serialises the entire run as JSON.
- `SaveService.VERSION` is `2`; migration logic lives in `scripts/services/save_service.gd`.
- Settings, key bindings, UI layout and factory view are stored inside the same run save.
- The main menu exposes **New Game**, **Continue** and **Load Saved Game** against that one file.
- There is no profile ID, save-slot list, account login, cloud sync, telemetry consent or social identity.
- Multiplayer identity is a transient callsign plus peer ID. It is not persisted and is not an account.
- Mods are local, and the content hash now provides a compatibility check for multiplayer.

This is acceptable for a single-player local game but not sufficient for social account linking or
cross-device profiles.

## 2. Goals

1. Keep local/offline play as the default; an account must never be required for the base game.
2. Introduce a stable profile identity that survives renames, platform changes and save migrations.
3. Allow one profile to link one or more social/platform identities.
4. Support optional cloud saves and cross-device continuation.
5. Preserve existing saves through a migration path.
6. Meet privacy, security and platform-policy requirements before any account feature ships.

## 3. Non-goals for the first pass

- Public social feeds, friends lists or voice chat.
- Buying/selling accounts or trading saves.
- Cross-platform entitlement checks.
- A full authoritative online economy.
- Social login for dedicated servers.

## 4. Profile model

Recommended record:

```json
{
  "profile_id": "uuid-v4",
  "display_name": "Pilot",
  "created_at": "2026-12-04T12:00:00Z",
  "last_seen_at": "2026-12-04T12:00:00Z",
  "schema_version": 1,
  "linked_identities": [
    { "provider": "steam", "subject": "7656119...", "display_name": "Pilot", "linked_at": "..." }
  ],
  "settings": { "ui_scale": 1.0, "music": true },
  "save_slots": [
    { "slot": 1, "name": "Main run", "revision": 12, "updated_at": "...", "checksum": "sha256:..." }
  ],
  "stats": { "playtime_seconds": 0, "credits_earned": 0 },
  "achievements": { "first_ore": "2026-12-04T12:01:00Z" }
}
```

Requirements:

- `profile_id` must be generated locally once and never derived from a display name.
- A profile must support at least three save slots plus an autosave slot.
- Settings and key bindings should move out of the run save into a separate settings file.
- Save slots need a monotonically increasing `revision` and a checksum.
- The profile must record which platform identities are linked and when.
- A profile may have zero linked identities (guest/local profile).
- The profile must be usable offline; cloud fields are optional metadata.

## 5. Identity and linking requirements

### Providers

Priority order for a PC/Steam release:

1. **Steam** as the primary platform identity (SteamID + auth ticket/session validation).
2. **Email magic link or OAuth** as a fallback for non-Steam builds.
3. Optional: Google, Apple, Discord or Epic depending on target platforms.

Do not implement social login just to collect accounts. Link only when there is a concrete benefit:
cloud saves, cross-device progression, friends/leaderboards, or entitlement recovery.

### Provider onboarding costs

| Provider | What is required |
| --- | --- |
| Steam | Steamworks partner account, App ID, auth session ticket or OpenID, published privacy policy |
| Google | Google Cloud project, OAuth consent screen, client ID, verified redirect URIs, possible app verification |
| Apple | Apple Developer account, Sign in with Apple capability, Services ID/key, redirect configuration |
| Discord | Discord Developer Portal app, OAuth2 client, redirect URI, scopes, privacy policy |
| Epic | Epic Games developer account and the relevant Online Services/identity configuration |

Each provider needs its own app registration, consent screen, redirect URI allowlist, scope review
and policy page. Budget legal/product review for each additional provider.

### Linking flows

- **Link from an existing guest profile:** user signs in, backend returns a link challenge, the local
  profile is attached to the identity.
- **Link from an existing account:** user adds another provider from profile settings.
- **Create account from existing local profile:** local profile becomes the first save.
- **Sign in on a new device:** fetch profile and save list; choose cloud slot or start local.
- **Unlink:** allowed only if another authentication method remains; otherwise warn that the profile
  would become unrecoverable.
- **Merge:** if two profiles exist for the same person, provide a host-validated merge flow with an
  explicit preview. Never silently merge two cloud saves.

### Identity rules

- One identity (`provider` + `subject`) maps to at most one profile.
- One profile may link at most one identity per provider unless the provider supports multiple
  accounts and the product explicitly allows it.
- Display names are not unique and must not be used for login or ownership.
- Multiplayer callsigns remain separate from profile display names and must be sanitised.
- Never expose provider tokens, email addresses or raw Steam tickets to other peers.

## 6. Cloud save requirements

- Cloud sync is opt-in and per-slot.
- Upload only after a successful local atomic write.
- Keep at least the last two cloud revisions and one local backup.
- Resolve conflicts with an explicit user choice:
  - keep local,
  - use cloud,
  - duplicate both as separate slots.
- Do not attempt a blind JSON merge of two divergent run saves.
- Store `revision`, `updated_at`, `checksum`, `content_hash`, `game_version` and `mod_list` with each
  save.
- Reject or warn when the save's `content_hash` does not match the installed content.
- Enforce a size limit and show quota usage; JSON saves should be compressed before upload if needed.
- Sync must tolerate offline play and interrupted uploads.
- Cloud saves must not overwrite a newer local save without confirmation.

## 7. Security requirements

- Use OAuth 2.0 / OpenID Connect with PKCE or platform-native auth; never ship client secrets.
- Validate Steam auth tickets on a trusted backend, not only in the client.
- Store refresh tokens in the OS credential store (Windows Credential Manager, macOS Keychain,
  libsecret) rather than plain JSON.
- Rotate refresh tokens and support session revocation.
- Bind OAuth `state` and OIDC `nonce` to the login attempt.
- Rate-limit login, link, merge and save-upload endpoints.
- Use idempotency keys for uploads and achievement grants.
- Validate all save payloads server-side if a backend exists; do not trust client-supplied
  `profile_id`, `revision` or ownership fields.
- Log security events without logging tokens or full save contents.
- Provide account deletion and data export.

## 8. Privacy and compliance requirements

- Publish a privacy policy and terms of service before collecting accounts.
- Collect the minimum data needed: provider subject, display name, save metadata, timestamps.
- Obtain consent for optional analytics/telemetry; keep it separate from essential account data.
- Provide a data export and deletion path, including cloud saves and linked identities.
- Define retention windows for deleted accounts, backups and logs.
- Add an age gate and parental-consent path where required (for example COPPA/GDPR-K).
- Document subprocessors and data residency.
- If Steam is used, follow the Steam Privacy Policy and Steamworks requirements; do not imply
  Valve endorses the game.
- Treat mod data and user-generated names as untrusted input.

## 9. Architecture options

| Option | What it gives | Cost | Recommendation |
| --- | --- | --- | --- |
| A. Local profiles + Steam Cloud | Multiple local profiles, cloud sync on Steam, no custom backend | Low | Start here for a Steam-first release |
| B. Custom account service | Cross-platform identity, web profile, social linking | Medium-high | Add when cross-platform progression is funded |
| C. Platform-native identity only | Store-specific accounts and cloud | Medium | Use if shipping on several stores without a unified account |
| D. Full social backend | Friends, feeds, guilds, cross-platform presence | High | Out of scope |

Recommended sequence:

1. Local profile/slot refactor and atomic saves.
2. Steam identity + Steam Cloud.
3. Optional custom backend for cross-platform linking if the product needs it.
4. Social features only after identity and moderation are stable.

## 10. Migration from the current save

1. On first launch after the profile update, read `user://orebound_save.json`.
2. Create a local profile named from the current callsign or `Pilot`.
3. Assign a new `profile_id` and put the legacy save in slot 1.
4. Keep the legacy file untouched for one release as a fallback.
5. Write the new profile under a profile-specific directory.
6. If the legacy save fails validation, show a recovery screen rather than overwriting it.
7. Record the migration in logs and expose a "restore legacy save" option.

Suggested layout:

```text
user://profiles/<profile_id>/profile.json
user://profiles/<profile_id>/settings.json
user://profiles/<profile_id>/saves/slot_1.json
user://profiles/<profile_id>/saves/autosave.json
user://profiles/<profile_id>/backups/
```

## 11. Code impact

- `scripts/autoloads/game.gd`: replace the single `SAVE_PATH`/`BACKUP_PATH` flow with
  profile-aware slot paths, atomic writes, checksums and a profile metadata block.
- `scripts/services/save_service.gd`: add schema migrations for profile IDs, slots and settings.
- `scripts/world/main.gd`: replace the one-file **Continue**/**Load** buttons with profile and slot
  selection; add account/link UI.
- New autoload/service: `profile_service.gd` for local profiles, slots, migration and metadata.
- New optional service: `account_service.gd` for OAuth/Steam linking and cloud-save calls.
- `scripts/autoloads/net.gd`: carry the profile ID or platform identity alongside the existing
  callsign; never trust client-supplied identity for ownership.
- `project.godot`: register new autoloads and platform feature flags.
- Save migrations must preserve the current `SAVE_PATH` as a legacy import source.

Suggested profile directory layout and metadata are described above.

## 12. Acceptance criteria

- A new player can play entirely offline without creating an account.
- Existing saves migrate without data loss and can be rolled back.
- A profile can be linked to Steam and at least one secondary provider.
- Unlinking is blocked if it would orphan the profile.
- Cloud conflict handling never silently discards a save.
- Saves are written atomically and checksummed.
- Account deletion removes cloud saves, linked identities and profile metadata within the documented
  retention window.
- Tokens are not stored in plain text or exposed in logs.
- The game clearly communicates what is stored locally, what is synced, and what is public.

## 13. Open decisions

- Is cross-platform progression required, or is Steam Cloud enough?
- Which providers beyond Steam are actually needed?
- Should profiles be shareable on one machine (family/same PC)?
- Are achievements and stats per profile or per platform account?
- What is the support policy for modded saves in cloud sync?
- Who operates the backend, and what is the uptime/privacy budget?
