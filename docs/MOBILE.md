# Orebound — Android & iOS

![Mobile touch layout](preview_mobile.png)

![Mobile station layout](preview_mobile_station.png)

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
- **Touch controls** combine an analog movement stick with native
  `TouchScreenButton` action nodes:
  - left thumb: a safe-area-aware analog stick — vertical is thrust/brake,
    horizontal is turn; push diagonally to thrust and turn at once
  - right thumb: FIRE, MINE, SCAN, DOCK, AUTO
  - top centre: pause / back
  - the stick is read directly in `_input` with explicit finger tracking, so it
    does not depend on `Control.gui_input` hit-testing; the capture radius is
    1.65× the drawn base and a finger may leave the base while steering
  - action buttons are `TouchScreenButton` nodes; hit areas are 8% larger than
    the drawn circles
  - holding the stick or a button while the app loses focus is released through
    `NOTIFICATION_PAUSED`, preventing stuck movement or FIRE after a phone call
    or app switch
- **Mobile layout** uses a compact top-left flight card (ship, credits, hull,
  shield, cargo, fuel), a collapsible mission log in the top-right, and the
  minimap below that log header. The keyboard prompt, help panel and news ticker
  are hidden while touch controls are visible; AUTO sits clear of the
  mission-log gutter. Toasts are bottom snackbars while docked and mid-lower
  banners in flight. When docked the station uses the full safe-area width and
  the persistent mission log is hidden. Modal panels stay inside the safe area.
- **Station UI on small screens** is a full-safe-area window with larger titles,
  credits and 44px navigation/action buttons. Page subtitles and desktop-only
  footer instructions are hidden. Recipe cards promote the output to a bright
  `OUTPUT → …` line and hide CRAFT INPUTS links; market rows simplify price text;
  contract cards drop the long description. Dialogue adds a dim backdrop and
  hides the flight chrome.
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
# Force the touch overlay on a desktop; the overlay has a mouse fallback for
# layout and input testing on non-touch machines.
.\play.ps1 --autostart -Touch
```

## Visual quality

`VISUALS` in the main or pause menu cycles **AUTO / HIGH / BALANCED / LOW**.

| Tier | What it enables |
| --- | --- |
| `auto` (default) | HIGH on desktop, BALANCED on phones and tablets. |
| `high` | Glow, colour grading, vignette, two nebula layers, practical lights. |
| `balanced` | Glow, light grading, one nebula layer, practical lights. |
| `low` | Flat renderer, no glow/vignette/nebula. Fastest on old phones. |

The pass runs on the GL Compatibility renderer, so it does not require Vulkan.
Gameplay, HUD layout and save data are unaffected by the setting.

## Touch input reliability

The 0.1alpha overlay used child `Control` touch zones with `gui_input` handlers
and translated events into InputMap actions. It passed direct-handler tests but
did not work reliably on real phones. The 0.2alpha overlay uses two proven paths:

- **Movement** is an analog stick read directly in `_input` with an explicit
  finger index. This bypasses `Control` GUI hit-testing entirely and keeps
  working when the thumb leaves the drawn base.
- **Actions** are `TouchScreenButton` nodes, which are designed for gameplay
  input and support multi-touch natively. The parent `Control` only draws the
  visual skin and has `mouse_filter = IGNORE`; it does not intercept touches.

A digital four-way pad was tried between those two versions, but it does not
translate the desktop forward-thrust / left-right-rotate scheme well: the player
needs two fingers to thrust and steer, or repeated tap-turns. The analog stick
lets one thumb do both and gives proportional turn strength.

The selftest pushes real `InputEventScreenTouch` and `InputEventScreenDrag`
events through the viewport and requires the stick to thrust, turn, brake and
release, requires FIRE to press/hold/release, and checks that the stick and a
held button coexist. This is deliberately different from the old tests, which
called handlers directly and could pass even when device input was broken.

**Self-critique:** a fixed-base analog stick is predictable but less adaptable to
very small hands than a floating stick. The action cluster is still dense on a
5-inch phone. The next mobile pass should add adjustable button scale/opacity and
an optional floating-stick mode after real-device feedback.

## Small-screen layout review

The 0.3alpha pass follows the same hierarchy used by map and trading apps on
phones: persistent information stays in the top corners, primary actions stay
under the thumbs, and the map is a corner widget rather than a play-field
overlay. The mission log is collapsed by default and expands on tap; dialogue is
a modal with a dimmed background. In the station, the desktop window becomes a
full-safe-area page, navigation and action buttons are at least 44px tall, and
the output of each recipe is the brightest line in its card.

**Self-critique:** the station still uses a 16-page vertical rail on phones. It
scrolls and is finger-sized now, but a bottom category bar plus a page segmented
control would be the next step. The fixed stick base is also still a compromise.

### 0.3alpha2 dialogue hotfix

The 0.3alpha dialogue backdrop is hidden when the last transmission closes, and
hidden CONTINUE/SKIP buttons release keyboard/gamepad focus. The active station
tab regains focus when docked, so Android/iOS touch and desktop menu navigation
work immediately after the dialogue ends. A selftest asserts the backdrop is
gone after `clear_dialogue()`.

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

- `Orebound-0.4alpha5-windows.exe`
- `Orebound-0.4alpha5-linux.x86_64`
- `Orebound-0.4alpha5-android.apk`
- `Orebound-0.4alpha5-ios-xcode.zip` (open the `.xcodeproj`, set Team/provisioning, archive)
- `SHA256SUMS.txt`

Run `.\build_mobile.ps1 -Target android` on a configured Android SDK/JDK machine,
or `.\build_mobile.ps1 -Target ios` on macOS for a signed `.ipa`.
