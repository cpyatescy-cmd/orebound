# Builds the Android or iOS export of Orebound.
#
#   .\build_mobile.ps1 -Target android        # debug-friendly APK
#   .\build_mobile.ps1 -Target android-aab    # Play Store AAB (requires Gradle build template)
#   .\build_mobile.ps1 -Target ios            # Xcode project (macOS only)
#
# Android requires OpenJDK 17 and the Android SDK to be configured in Godot's
# editor settings. iOS requires macOS + Xcode. See docs/MOBILE.md.

param(
    [ValidateSet("android", "android-aab", "ios")]
    [string]$Target = "android",
    [string]$Godot = "",
    [switch]$Debug
)

$ErrorActionPreference = "Stop"

function Find-Godot {
    if ($Godot -ne "") { return $Godot }
    $candidates = @(
        "C:\Users\chris\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64.exe",
        (Get-Command godot -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source -ErrorAction SilentlyContinue)
    ) | Where-Object { $_ -and (Test-Path $_) }
    $candidates = @($candidates)
    if ($candidates.Count -eq 0) {
        throw "Godot 4.7 executable not found. Pass -Godot <path>."
    }
    return [string]$candidates[0]
}

$godotExe = Find-Godot
$root = $PSScriptRoot
$mode = if ($Debug) { "--export-debug" } else { "--export-release" }

switch ($Target) {
    "android" {
        $sdk = if ($env:ANDROID_HOME) { $env:ANDROID_HOME } elseif ($env:ANDROID_SDK_ROOT) { $env:ANDROID_SDK_ROOT } else { Join-Path $env:LOCALAPPDATA "Android\Sdk" }
        if (-not (Test-Path $sdk)) {
            throw "Android SDK not found at '$sdk'. Install Android Studio/SDK and set ANDROID_HOME. See docs/MOBILE.md."
        }
        $out = Join-Path $root "builds\android\Orebound-debug.apk"
        if (-not $Debug) { $out = Join-Path $root "builds\android\Orebound.apk" }
        New-Item -ItemType Directory -Force (Split-Path $out) | Out-Null
        Write-Host "Exporting Android APK -> $out"
        & $godotExe --headless --path $root $mode "Android" $out
        exit $LASTEXITCODE
    }
    "android-aab" {
        Write-Host "Set gradle_build/use_gradle_build=true and gradle_build/export_format=1 in export_presets.cfg, then export the Android preset to a .aab path." -ForegroundColor Yellow
        Write-Host "Install the Android build template from Godot: Project -> Install Android Build Template." -ForegroundColor Yellow
        throw "AAB export needs the Gradle build template and a configured release keystore."
    }
    "ios" {
        if (-not $IsMacOS) {
            throw "iOS export requires macOS with Xcode. See docs/MOBILE.md."
        }
        $out = Join-Path $root "builds/ios/Orebound.ipa"
        New-Item -ItemType Directory -Force (Split-Path $out) | Out-Null
        Write-Host "Exporting iOS project -> $out"
        & $godotExe --headless --path $root $mode "iOS" $out
        exit $LASTEXITCODE
    }
}
