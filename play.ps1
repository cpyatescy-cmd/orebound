# Launches Orebound, auto-detecting the Godot 4 executable.
#
#   .\play.ps1                        play the game
#   .\play.ps1 -Editor                open the Godot editor
#   .\play.ps1 -Headless -Test        run the headless test suite
#   .\play.ps1 -Screenshot            save a preview to _shot.png and quit
#   .\play.ps1 -Screenshot -Dock      capture the station interface instead
#   .\play.ps1 -Screenshot -Dock -Factory  capture the factory-floor tab instead
#   .\play.ps1 -Screenshot -Dock -NpcFactory capture the view-only NPC factory example
#   .\play.ps1 -Screenshot -Dock -Market  capture the market / limit-order page
#   .\play.ps1 -Screenshot -Dock -Fabricate capture the fabrication recipe table
#   .\play.ps1 -Screenshot -Dock -Contracts capture the contract type sub-tabs
#   .\play.ps1 -Screenshot -Dock -Cargo capture the cargo manifest and transfer panel
#   .\play.ps1 -Screenshot -NpcOffer capture a random NPC trade/contract hail
#   .\play.ps1 -Screenshot -Dock -Shipyard capture the shipyard/ship models instead
#   .\play.ps1 -Screenshot -Dock -Upgrades capture the hull upgrade lines
#   .\play.ps1 -Screenshot -Dock -Fleet capture hired and available officers
#   .\play.ps1 -Screenshot -Dock -Ledger capture the social/ledger tab
#   .\play.ps1 -Screenshot -Dock -Starmap  capture the graphical star map instead
#   .\play.ps1 -Screenshot -Menu     capture the main menu instead
#   .\play.ps1 -Screenshot -Intro    capture the opening character sequence
#   .\play.ps1 -Screenshot -Dock -Story capture the storyline hub
#   .\play.ps1 -Screenshot -PauseMenu capture the in-game save/options menu
#   .\play.ps1 --flight3d             start in the experimental 3D flight view
#   .\play.ps1 --autostart -Touch      force the mobile touch overlay on desktop
#   .\play.ps1 -Server                run the headless dedicated server
#   .\play.ps1 -Server -Port 8790 -Seed 12345
#   .\play.ps1 -Stop                  stop the running dedicated server cleanly
#   .\play.ps1 -Server -LogFile "C:\logs\orebound.log"
#   .\play.ps1 -Admin                 connect to the running server's admin console
#   .\play.ps1 -Admin -Command status run one admin command and exit
#   .\play.ps1 --autostart           skip the main menu (smoke tests)
#
# Flags may be written -Headless or --headless; unknown flags pass through to
# Godot untouched. Game-only flags are always forwarded after a "--" separator
# so Godot hands them to the project instead of the engine.

$adminMode = $false
$adminCommand = $null
for ($i = 0; $i -lt $args.Count; $i++) {
    $raw = [string]$args[$i]
    $key = $raw.TrimStart("-").ToLower()
    if ($key -eq "admin") { $adminMode = $true }
    if ($key -eq "stop") {
        $adminMode = $true
        if ([string]::IsNullOrWhiteSpace($adminCommand)) { $adminCommand = "stop" }
    }
    if ($key -in @("command", "admincommand") -and $i + 1 -lt $args.Count) {
        $adminCommand = [string]$args[$i + 1]
        $i++
    }
}
if ($adminMode) {
    $adminHost = "127.0.0.1"
    $adminPort = 8788
    Write-Host "Orebound admin console -> ${adminHost}:${adminPort}" -ForegroundColor Cyan
    Write-Host "Commands: help, status, players, mods, content, log, pvp, seed <n>, kick <peer>, say <text>, save, stop" -ForegroundColor DarkGray
    try {
        $client = New-Object System.Net.Sockets.TcpClient
        $client.Connect($adminHost, $adminPort)
        $stream = $client.GetStream()
        $writer = New-Object System.IO.StreamWriter($stream)
        $writer.AutoFlush = $true
        Start-Sleep -Milliseconds 150
        while ($stream.DataAvailable) {
            $buf = New-Object byte[] 4096
            $n = $stream.Read($buf, 0, $buf.Length)
            if ($n -le 0) { break }
            Write-Host ([Text.Encoding]::UTF8.GetString($buf, 0, $n)) -NoNewline
        }
        if (-not [string]::IsNullOrWhiteSpace($adminCommand)) {
            $writer.WriteLine($adminCommand)
            Start-Sleep -Milliseconds 250
            while ($stream.DataAvailable) {
                $buf = New-Object byte[] 4096
                $n = $stream.Read($buf, 0, $buf.Length)
                if ($n -le 0) { break }
                Write-Host ([Text.Encoding]::UTF8.GetString($buf, 0, $n)) -NoNewline
            }
            $client.Close()
            exit 0
        }
        while ($true) {
            $line = Read-Host "orebound-admin"
            if ([string]::IsNullOrWhiteSpace($line)) { continue }
            $writer.WriteLine($line)
            Start-Sleep -Milliseconds 180
            while ($stream.DataAvailable) {
                $buf = New-Object byte[] 4096
                $n = $stream.Read($buf, 0, $buf.Length)
                if ($n -le 0) { break }
                Write-Host ([Text.Encoding]::UTF8.GetString($buf, 0, $n)) -NoNewline
            }
            if ($line.Trim().ToLower() -in @("stop", "quit", "exit")) { break }
        }
        $client.Close()
    } catch {
        Write-Host "Could not connect. Start the server first with: .\play.ps1 -Server" -ForegroundColor Red
        Write-Host $_.Exception.Message -ForegroundColor DarkGray
        exit 1
    }
    exit 0
}

$godot = $null

# 1. An explicit install on PATH wins.
$cmd = Get-Command godot, godot4 -ErrorAction SilentlyContinue | Select-Object -First 1
if ($cmd) { $godot = $cmd.Source }

# 2. Otherwise find the winget package. Prefer the standard build: the
#    "_console" wrapper spawns a child process and can linger on exit.
if (-not $godot) {
    $exes = Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages" -Filter "Godot_v4*.exe" -Recurse -ErrorAction SilentlyContinue
    $pick = $exes | Where-Object { $_.Name -notmatch "_console" } | Sort-Object FullName -Descending | Select-Object -First 1
    if (-not $pick) { $pick = $exes | Sort-Object FullName -Descending | Select-Object -First 1 }
    if ($pick) { $godot = $pick.FullName }
}

# 3. Last resort: a manual install location.
foreach ($p in @("C:\Program Files\Godot\Godot_v4.exe", "C:\Program Files\Godot\Godot.exe", "$env:USERPROFILE\scoop\apps\godot\current\godot.exe")) {
    if (-not $godot -and (Test-Path $p)) { $godot = $p }
}

if (-not $godot) {
    Write-Host "Godot 4 was not found." -ForegroundColor Red
    Write-Host "Install it with:  winget install GodotEngine.GodotEngine" -ForegroundColor Yellow
    exit 1
}

$engine = @("--path", $PSScriptRoot)
$user = @()
$editorMode = $false
$valueFlags = @{
    "mode" = "--mode"
    "port" = "--port"
    "seed" = "--seed"
    "server-name" = "--server-name"
    "servername" = "--server-name"
    "log-file" = "--log-file"
    "logfile" = "--log-file"
}
for ($i = 0; $i -lt $args.Count; $i++) {
    $a = [string]$args[$i]
    $key = $a.TrimStart("-").ToLower()
    switch ($key) {
        "headless"   { $engine += "--headless" }
        "editor"     { $editorMode = $true; $engine += "--editor" }
        "test"       { $user += "--selftest" }
        "selftest"   { $user += "--selftest" }
        "screenshot" { $user += "--screenshot" }
        "dock"       { $user += "--dock" }
        "factory"    { $user += "--factory" }
        "npc-factory" { $user += "--npc-factory" }
        "npc_factory" { $user += "--npc-factory" }
        "npcfactory"  { $user += "--npc-factory" }
        "market"     { $user += "--market" }
        "fabricate"  { $user += "--fabricate" }
        "contracts"  { $user += "--contracts" }
        "cargo"      { $user += "--cargo" }
        "npc-offer"  { $user += "--npc-offer" }
        "npcoffer"   { $user += "--npc-offer" }
        "story"      { $user += "--story" }
        "intro"      { $user += "--intro" }
        "shipyard"   { $user += "--shipyard" }
        "upgrades"   { $user += "--upgrades" }
        "fleet"      { $user += "--fleet" }
        "ledger"     { $user += "--ledger" }
        "starmap"    { $user += "--starmap" }
        "autostart"  { $user += "--autostart" }
        "touch"      { $user += "--touch" }
        "mobile"     { $user += "--mobile" }
        "mining"     { $user += "--mining" }
        "belt"       { $user += "--belt" }
        "hub"        { $user += "--hub" }
        "combat"     { $user += "--combat" }
        "gallery"    { $user += "--gallery" }
        "ships"      { $user += "--ships" }
        "dev"        { $user += "--dev" }
        "menu"       { $user += "--menu" }
        "pausemenu"  { $user += "--pausemenu" }
        "flight3d"   { $user += "--flight3d" }
        "server"     { $engine += "--headless"; $user += "--server" }
        default {
            if ($valueFlags.ContainsKey($key) -and $i + 1 -lt $args.Count) {
                $user += $valueFlags[$key]
                $user += [string]$args[$i + 1]
                $i++
            } else {
                $engine += $a
            }
        }
    }
}
$all = $engine
if ($user.Count -gt 0) { $all += "--"; $all += $user }

Write-Host "Using $godot" -ForegroundColor DarkGray
if ($editorMode) {
    $proc = Start-Process -FilePath $godot -ArgumentList $all -NoNewWindow -Wait -PassThru
    exit $proc.ExitCode
}
# Run through a line filter so Godot's known static-StringName teardown
# diagnostics do not obscure real output when the process is force-quit.
& $godot @all 2>&1 | ForEach-Object {
    $line = [string]$_
    if ($line -match 'BUG: Unreferenced static string to 0:') { return }
    if ($line -match '^\s*at: unref \(core/string/string_name\.cpp') { return }
    Write-Output $line
}
exit $LASTEXITCODE
