# Orebound — Android & iOS

![Mobile touch layout](preview_mobile.png)

Orebound now ships as a landscape mobile game with a touch-first control layer,
safe-area-aware HUD layout and Android/iOS export presets. The game renderer is
**GL Compatibility**, which is the safest choice for the widest range of phones
and also the only renderer supported by the iOS Simulator.

## What the mobile build changes

- **Landscape, sensor orientation** (`display/window/handheld/orientation=4`).
- **1280×720 logical surface on phones/tablets** with `canvas_items` stretch and
  `keep_height` aspect. This is the Godot-recommended mobile baseline and makes
  the 10–13px UI readable on 1080p+ devices. Desktop keeps its 1600×900 design
  surface.
- **Safe-area insets** from `DisplayServer.get_display_safe_area()` are applied
  to the HUD, station windows and touch controls, so notches, punch-holes and
  rounded corners do not cover buttons or text.
- **Touch controls** use dedicated touch-zone Controls around a large left stick
  and right-thumb buttons, so dragging the stick and holding FIRE work at the
  same time:
  - left thumb: turn (horizontal) and thrust/brake (vertical)
  - right thumb: FIRE, MINE, SCAN, DOCK, AUTO
  - top centre: pause / back
- **Mobile layout** places the minimap beside the status panel, clear of the
  thumb stick. When docked the station uses the full safe-area width and the
  persistent mission log is hidden. Modal panels stay inside the safe area.
- **Autosave** on Android/iOS pause or focus loss.
- **Android back button** closes the station, advances dialogue, closes the
  pause menu or opens the pause menu, in that order.
- `Engine.max_fps = 60` on mobile to reduce heat and battery drain.
- ETC2/ASTC texture import is enabled for mobile.

## Runtime settings

The touch layer is automatic:

| Setting | Behaviour |
| --- | --- |
| `auto` (default) | Show on Android/iOS and detected touchscreens. |
| `on` | Always show (useful on a desktop touch monitor or with `--touch`). |
| `off` | Never show. Physical keyboard/gamepad still works. |

Change it in **Station → Skills → Accessibility & Settings → TOUCH CONTROLS**.

Useful test flags:

```powershell
# Force the touch overlay on a desktop for layout testing
.\play.ps1 --autostart -Touch

# Emulate touch from mouse in the editor:
# Project Settings → Input Devices → Pointing → Emulate Touch From Mouse
```

## Android

### Requirements (official Godot guidance)

- **OpenJDK 17** (Temurin recommended).
- **Android Studio Iguana (2023.2.1) or newer**, with:
  - Android SDK Platform-Tools 35.0.0+
  - Android SDK Build-Tools 35.0.1
  - Android SDK Platform 35
  - Android SDK Command-line Tools
  - NDK r28b (`28.1.13356709`)
  - CMake 3.10.2.4988404
- In Godot: **Editor → Editor Settings → Export → Android**:
  - Java SDK Path → your JDK 17 folder
  - Android SDK Path → `%LOCALAPPDATA%\Android\Sdk` (contains `platform-tools\adb`)

The project already contains an **Android** preset:

- package: `com.orebound.game` (change this before publishing)
- architectures: `arm64-v8a` and `armeabi-v7a`
- format: APK (set Gradle build + export format AAB for Google Play)
- immersive fullscreen, landscape
- `INTERNET` permission (multiplayer / local APIs)

### Debug APK

Godot can generate a debug keystore automatically:

```powershell
& "C:\path\to\Godot_v4.7.2-stable_win64.exe" --headless --path . `
  --export-debug "Android" "builds\android\Orebound-debug.apk"
```

Install it with `adb install -r builds\android\Orebound-debug.apk`.

### Release APK / Play Store AAB

Generate a keystore once:

```powershell
keytool -v -genkey -keystore orebound-release.keystore -alias orebound `
  -keyalg RSA -validity 10000
```

Fill the **Keystore → Release** fields in the Android preset, then either:

- keep `gradle_build/export_format=0` for an APK, or
- enable Gradle build and set `gradle_build/export_format=1` for an AAB.

The Play Store requires an AAB for new apps and a release keystore.

### Icons

Provide at least:

- main icon 192×192
- adaptive foreground 432×432
- adaptive background 432×432
- optional monochrome 432×432

Keep critical icon detail inside the central 264 px safe circle.

## iOS

### Requirements (official Godot guidance)

- A **Mac with Xcode** installed.
- Godot export templates (already installed for 4.7.2).
- An Apple Developer account with:
  - a 10-character **Team ID** (for example `ABCDE12XYZ`)
  - a unique **Bundle Identifier** (for example `com.yourstudio.orebound`)
  - development/distribution certificates and provisioning profiles.

The project contains an **iOS** preset with placeholder values:

- bundle identifier: `com.orebound.game`
- team ID: empty — fill this in before exporting
- project only / signing fields left at defaults

### Export and run

1. On macOS, open the project in Godot 4.7.2.
2. **Project → Export → iOS**.
3. Set the App Store Team ID and bundle identifier.
4. Export to `builds/ios/`.
5. Open the generated `.xcodeproj` in Xcode.
6. Select a device or simulator and build.

The iOS Simulator only supports the **Compatibility** renderer. Orebound uses
GL Compatibility, so it is simulator-compatible. Real devices support the same
renderer.

### App Store checklist

- App icon set and launch screen.
- Privacy usage strings for any capability you enable (camera, microphone,
  photo library). Orebound does not request these by default.
- Version/build numbers in the preset.
- Archive in Xcode, validate, then upload to App Store Connect.

## Signing and secrets

Do not commit:

- release keystores or their passwords
- provisioning profiles
- `builds/` output

`export_presets.cfg` is safe to commit; signing secrets can be supplied through
the documented Godot environment variables:

```text
GODOT_ANDROID_KEYSTORE_RELEASE_PATH
GODOT_ANDROID_KEYSTORE_RELEASE_USER
GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD
GODOT_IOS_PROVISIONING_PROFILE_UUID_DEBUG
GODOT_IOS_PROVISIONING_PROFILE_UUID_RELEASE
```

## Current workstation status

This repository was prepared on Windows. The Android release APK and Linux
`.x86_64` build are produced here, and the iOS export is a signed-Xcode-project
package (the `.ipa` itself must be built on macOS with Xcode).

Release artifacts are collected in `builds/release/`:

- `Orebound-0.1alpha-windows.exe`
- `Orebound-0.1alpha-linux.x86_64`
- `Orebound-0.1alpha-android.apk`
- `Orebound-0.1alpha-ios-xcode.zip` (open the `.xcodeproj`, set Team/provisioning, archive)
- `SHA256SUMS.txt`

Run `.\build_mobile.ps1 -Target android` on a configured Android SDK/JDK machine,
or `.\build_mobile.ps1 -Target ios` on macOS for a signed `.ipa`.
