# Captures the standard visual-regression screenshots for a release.
#
#   .\tools\capture_visuals.ps1
#   .\tools\capture_visuals.ps1 -Out docs/visuals
#
# Runs the game once per preset with -Screenshot, then copies the captures into
# the output folder as flight.png, belt.png, hub.png, combat.png, gallery.png,
# station.png, factory.png and menu.png.

param(
    [string]$Out = "docs/visuals"
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$play = Join-Path $root "play.ps1"
$outDir = Join-Path $root $Out
New-Item -ItemType Directory -Force -Path $outDir | Out-Null

$presets = @(
    @{ Name = "flight";  Args = @("-Screenshot") },
    @{ Name = "belt";    Args = @("-Screenshot", "-Belt") },
    @{ Name = "hub";     Args = @("-Screenshot", "-Hub") },
    @{ Name = "combat";  Args = @("-Screenshot", "-Combat") },
    @{ Name = "gallery"; Args = @("-Screenshot", "-Gallery") },
    @{ Name = "ships";   Args = @("-Screenshot", "-Ships") },
    @{ Name = "station"; Args = @("-Screenshot", "-Dock") },
    @{ Name = "factory"; Args = @("-Screenshot", "-Dock", "-Factory") },
    @{ Name = "menu";    Args = @("-Screenshot", "-Menu") }
)

$files = @{
    flight = "_shot.png"
    belt = "_shot_belt.png"
    hub = "_shot_hub.png"
    combat = "_shot_combat.png"
    gallery = "_shot_gallery.png"
    ships = "_shot_ships.png"
    station = "_shot_station.png"
    factory = "_shot_factory.png"
    menu = "_shot_menu.png"
}

foreach ($preset in $presets) {
    Write-Host "Capturing $($preset.Name)..." -ForegroundColor Cyan
    $captureArgs = $preset.Args
    & $play @captureArgs
    $source = Join-Path $root $files[$preset.Name]
    if (-not (Test-Path $source)) {
        Write-Warning "No capture produced for $($preset.Name) ($source)"
        continue
    }
    Copy-Item $source (Join-Path $outDir "$($preset.Name).png") -Force
}

Write-Host "Visual captures written to $outDir" -ForegroundColor Green
