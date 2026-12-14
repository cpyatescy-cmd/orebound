# FMOD audio

Orebound uses **FMOD Studio** for desktop audio. Gameplay calls semantic sound
kinds through `scripts/autoloads/audio.gd`; that service plays FMOD events when
the extension and banks are present, and falls back to the original procedural
synthesizer when they are not.

## Version pin

| Component | Version |
| --- | --- |
| Godot | 4.8 |
| FMOD GDExtension | `utopia-rise/fmod-gdextension` 6.1.0 |
| FMOD runtime in the extension | 2.03.06 |
| FMOD Studio used to build banks | 2.03.16 |

The extension was built for Godot 4.5 (`compatibility_minimum = 4.5`) and is
loaded on 4.8. FMOD Studio 2.03.16 builds banks in the 2.03 format used by the
2.03.06 runtime. Keep the Studio major/minor version in step with the runtime
when upgrading either.

The editor plugin is intentionally **not enabled**. The extension is loaded by
Godot from `addons/fmod/fmod.gdextension`, and the game loads banks itself. This
avoids depending on editor tooling that changes between extension releases.
`Audio` also calls `FmodServer.update()` every frame and selects a working
desktop output driver, since the release's `FmodManager` autoload uses APIs that
are not present in this build.

## Layout

```text
audio/fmod/
  Orebound/               FMOD Studio project (ignored by Godot)
    Orebound.fspro
    Metadata/
    Assets/               WAVs imported by FMOD Studio
  source/                 generated source WAVs (ignored by Godot)
assets/audio/fmod/banks/
  Desktop/
    Master.strings.bank
    Master.bank
    SFX.bank
    Music.bank
    UI.bank
    Ambient.bank
tools/fmod/
  generate_audio.js       deterministic placeholder synthesis
  author_project.js       FMOD Studio scripting: buses, banks, events
  build_banks.ps1         full regeneration + bank build
```

The built banks are committed so players, CI and machines without FMOD Studio
never need the authoring tool. The project and source WAVs are committed so the
banks can be rebuilt.

## Rebuild banks

Install FMOD Studio 2.03.16, then from the repository root:

```powershell
.\tools\fmod\build_banks.ps1
```

The script regenerates `audio/fmod/source`, clears generated editor state,
rewrites the FMOD project from `author_project.js`, and builds the Desktop
platform into `assets/audio/fmod/banks/Desktop`.

`fmodstudiocl.exe` is found under `C:\Program Files\FMOD SoundSystem`. Pass
`-FmodStudio "C:\path\to\fmodstudiocl.exe"` to override it.

## Buses and events

Buses: **Master**, **Music**, **SFX**, **UI**, **Ambient**.

| Event | Bank | 3D | Loop |
| --- | --- | --- | --- |
| `event:/Weapons/Pulse` | SFX | yes | no |
| `event:/Weapons/Missile` | SFX | yes | no |
| `event:/Weapons/Plasma` | SFX | yes | no |
| `event:/Weapons/Drone` | SFX | yes | no |
| `event:/Combat/Impact` | SFX | yes | no |
| `event:/Combat/Explosion` | SFX | yes | no |
| `event:/Combat/Collapse` | SFX | yes | no |
| `event:/Ship/Engine` | SFX | yes | yes |
| `event:/Ship/Alarm` | UI | no | no |
| `event:/Ship/Jump` | SFX | yes | no |
| `event:/UI/Click` | UI | no | no |
| `event:/UI/Confirm` | UI | no | no |
| `event:/UI/Error` | UI | no | no |
| `event:/UI/Scan` | UI | no | no |
| `event:/UI/Chime` | UI | no | no |
| `event:/World/MiningLaser` | SFX | yes | yes |
| `event:/World/StationAmbience` | Ambient | yes | yes |
| `event:/World/AnomalyHum` | Ambient | yes | yes |
| `event:/Music/Explore` | Music | no | yes |
| `event:/Music/Combat` | Music | no | yes |

`audio.gd` maps the older semantic kinds (`pulse`, `hit`, `explosion`, `scan`,
`chime`, ...) onto these events. Engine pitch/volume follow ship speed; music
crossfades between Explore and Combat with `Game.in_combat`.

## Placeholder audio

`generate_audio.js` synthesizes original placeholder assets with deterministic
noise and oscillators. No third-party samples are used. Replace the WAVs in
`audio/fmod/source` (or replace events in FMOD Studio) when production audio is
available; the runtime mapping does not change.

## Licence and attribution

Orebound uses the free FMOD Indie licence. Shipping builds must show the FMOD
logo before user interaction and include the FMOD credit line. The game shows
the logo during startup (`assets/branding/fmod_logo.svg`) and lists the credit in
the in-game **CREDITS** panel.

FMOD Sound System, copyright © Firelight Technologies Pty, Ltd.
See <https://www.fmod.com/licensing> and <https://www.fmod.com/attribution>.
