param(
    [string]$FmodStudio = ""
)

$ErrorActionPreference = "Stop"

$root = Resolve-Path (Join-Path $PSScriptRoot "..\..")
$project = Join-Path $root "audio\fmod\Orebound"
$projectFile = Join-Path $project "Orebound.fspro"
$source = Join-Path $root "audio\fmod\source"
$banks = Join-Path $root "assets\audio\fmod\banks\Desktop"

if ($FmodStudio -ne "") {
    $cli = $FmodStudio
} else {
    $cli = Get-ChildItem "C:\Program Files\FMOD SoundSystem" -Directory -ErrorAction SilentlyContinue |
        Sort-Object Name -Descending |
        ForEach-Object { Join-Path $_.FullName "fmodstudiocl.exe" } |
        Where-Object { Test-Path $_ } |
        Select-Object -First 1
}

if (-not $cli -or -not (Test-Path $cli)) {
    throw "fmodstudiocl.exe not found. Install FMOD Studio or pass -FmodStudio <path>."
}

Write-Host "FMOD CLI: $cli"
Write-Host "Generating placeholder audio..."
node (Join-Path $PSScriptRoot "generate_audio.js") $source
if ($LASTEXITCODE -ne 0) { throw "Audio generation failed." }

# FMOD keeps editor state and restore points in the project. They are not source.
foreach ($generated in @(".cache", "Build", "Logs")) {
    $path = Join-Path $project $generated
    if (Test-Path $path) { Remove-Item -Recurse -Force $path }
}

Write-Host "Authoring FMOD project..."
& $cli -script (Join-Path $PSScriptRoot "author_project.js") $projectFile
if ($LASTEXITCODE -ne 0) {
    # fmodstudiocl occasionally fails the first time a project is opened.
    Write-Host "Retrying authoring once..."
    & $cli -script (Join-Path $PSScriptRoot "author_project.js") $projectFile
    if ($LASTEXITCODE -ne 0) { throw "FMOD authoring failed." }
}

Write-Host "Building Desktop banks..."
foreach ($unused in @("Assets\Haptics", "AudioTable")) {
    $path = Join-Path $project $unused
    if (Test-Path $path) { Remove-Item -Recurse -Force $path }
}
& $cli -build -platforms "Desktop" $projectFile
if ($LASTEXITCODE -ne 0) { throw "FMOD bank build failed." }

$built = @(Get-ChildItem $banks -Filter "*.bank" -ErrorAction SilentlyContinue)
$required = @("Master.strings.bank", "Master.bank", "SFX.bank", "Music.bank", "UI.bank", "Ambient.bank")
foreach ($name in $required) {
    if (-not (Test-Path (Join-Path $banks $name))) {
        throw "Missing built bank: $name"
    }
}

Write-Host ""
Write-Host ("Built {0} banks in {1}" -f $built.Count, $banks)
$built | Select-Object Name, Length | Format-Table -AutoSize
