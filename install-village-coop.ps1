# install-village-coop.ps1: installs (or removes) village-coop, an online co-op prototype for
# Resident Evil Village on Steam. Run it through Install.cmd / Uninstall.cmd.
#
# What it does:
#   1. Finds Resident Evil Village in your Steam libraries.
#   2. Downloads REFramework (nightly-01433) from its official GitHub release and checks each file's SHA-256.
#      Only dinput8.dll from REFramework.zip is used, plus the C# add-on (csharp-api.zip).
#   3. Copies the mod's files into the game's reframework folder.
#   4. Asks for your friend's SteamID64 and writes reframework\data\coopnet_config.json.
# Nothing of the game itself is changed: the mod is a dinput8.dll and a reframework folder next to re8.exe.
#
# Options (for testing): -GameDir <folder>  -ZipDir <folder with the two zips>  -FriendId <id>  -Uninstall

param(
    [string]$GameDir = "",
    [string]$ZipDir = "",
    [string]$FriendId = "",
    [switch]$Uninstall,
    [switch]$NoPause
)
$ErrorActionPreference = "Stop"
function Say($m) { Write-Host $m }
function Warn($m) { Write-Host $m -ForegroundColor Yellow }
function Fail($m) { Write-Host $m -ForegroundColor Red; if (-not $NoPause) { Read-Host "Press Enter to close" | Out-Null }; exit 1 }

# Pinned REFramework (the build village-coop is tested with; same as Molded Together for RE7).
$Release = "https://github.com/praydog/REFramework-nightly/releases/download/nightly-01433-d4611aef1d63effd3a736bdf9404ea702428017d"
$Files = @(
    @{ Name = "REFramework.zip"; Sha = "b3ff4f497be6f108ef494c2c02156b61b8d04f3171378ecc0dc28c218ee296b3" },
    @{ Name = "csharp-api.zip";  Sha = "87a909fedbec028ccd7017cc1dfb671d9f4206f07520bcb114fc6ecd74e8629b" }
)
$OurDinput = "cb1acc11be71184be1eb5c29ccea2db156a55eee861686b71bbc522865d2c98a"   # dinput8.dll inside that REFramework.zip
# Microsoft's .NET 10 runtime installer (Windows x64), started when .NET 10 is missing. SHA-512 from Microsoft's
# release metadata (dotnet/core release-notes/10.0/releases.json, 10.0.15).
$Dotnet = @{
    Name = "dotnet-runtime-10.0.15-win-x64.exe"
    Url = "https://builds.dotnet.microsoft.com/dotnet/Runtime/10.0.15/dotnet-runtime-10.0.15-win-x64.exe"
    Sha512 = "c202a6721d66f49086e087a58e31c448062b0718fdd66b31807d7b2b31673adae5d3ccb36fc7451e113172ce59913d6c8034a35d5cc1cf6b079d5b544f1f425b"
}
$GameFolderName = "Resident Evil Village BIOHAZARD VILLAGE"
$Here = Split-Path -Parent $MyInvocation.MyCommand.Path

function Find-Game {
    $roots = @()
    $steam = (Get-ItemProperty "HKCU:\Software\Valve\Steam" -ErrorAction SilentlyContinue).SteamPath
    if ($steam) {
        $steam = $steam -replace '/', '\'
        $roots += $steam
        $vdf = Join-Path $steam "steamapps\libraryfolders.vdf"
        if (Test-Path $vdf) {
            foreach ($line in Get-Content $vdf) {
                if ($line -match '"path"\s+"(.+)"') { $roots += ($Matches[1] -replace '\\\\', '\') }
            }
        }
    }
    foreach ($r in ($roots | Select-Object -Unique)) {
        $p = Join-Path $r "steamapps\common\$GameFolderName"
        if (Test-Path (Join-Path $p "re8.exe")) { return $p }
    }
    return $null
}

if (-not $GameDir) { $GameDir = Find-Game }
if (-not $GameDir -or -not (Test-Path (Join-Path $GameDir "re8.exe"))) {
    Fail "Resident Evil Village (Steam) was not found. Is it installed through Steam? (You can also run: install-village-coop.ps1 -GameDir `"<folder with re8.exe>`")"
}
Say "Resident Evil Village found: $GameDir"
$exeHere = (Resolve-Path (Join-Path $GameDir "re8.exe")).Path
$running = Get-Process re8 -ErrorAction SilentlyContinue | Where-Object { $_.Path -and ($_.Path -ieq $exeHere) }
if ($running) { Fail "Resident Evil Village is running. Close the game and run this again." }

$Rf = Join-Path $GameDir "reframework"
$OurFiles = @(
    "reframework\autorun\coop8_ghost.lua",
    "reframework\autorun\coop8_story.lua",
    "reframework\autorun\coop8_enemies.lua",
    "reframework\autorun\coop8_world.lua",
    "reframework\autorun\coop8_gimmicks.lua",
    "reframework\autorun\coop8_revive.lua",
    "reframework\autorun\coop8_menu.lua",
    "reframework\autorun\coop8_weapons.lua",
    "reframework\autorun\coop8_items.lua",
    "reframework\autorun\coop8_goals.lua",
    "reframework\autorun\coop8_carry.lua",
    "reframework\autorun\coop8_join.lua",
    "reframework\autorun\coop8_gamemenu.lua",
    "reframework\autorun\coop8_lobby.lua",
    "reframework\plugins\source\CoopNet.cs"
)
# Research and test tools from development builds; never part of a release (the save guard blocks saving).
$DevFiles = @("reframework\autorun\coop8_dev.lua", "reframework\autorun\coop8_probe.lua", "reframework\autorun\coop8_saveguard.lua",
              "reframework\autorun\coop8_flowtrace.lua", "reframework\data\coop8_run.lua")

if ($Uninstall) {
    $d = Join-Path $GameDir "dinput8.dll"
    if (Test-Path $d) {
        if ((Get-FileHash $d -Algorithm SHA256).Hash.ToLower() -eq $OurDinput) { Remove-Item $d; Say "Removed REFramework's dinput8.dll." }
        else { Warn "dinput8.dll is not the one this installer puts there (another mod?): left alone." }
    }
    foreach ($f in $OurFiles + $DevFiles) { $p = Join-Path $GameDir $f; if (Test-Path $p) { Remove-Item $p; Say "Removed $f" } }
    Say "village-coop is off. The reframework folder is left in place (it does nothing without dinput8.dll); delete it if you like."
    if (-not $NoPause) { Read-Host "Press Enter to close" | Out-Null }
    exit 0
}

# .NET 10 runtime (REFramework's C# add-on compiles the network plugin with it)
$hasNet = $false
try { $hasNet = [bool]((& dotnet --list-runtimes 2>$null) -match '^Microsoft\.NETCore\.App 10\.') } catch { }
if (-not $hasNet) {
    Warn "The .NET 10 runtime was not found. Install '.NET Runtime 10' (Windows x64) from https://dotnet.microsoft.com/download/dotnet/10.0, then start the game."
} else { Say ".NET 10 runtime: found." }

# Downloads (or the zips given with -ZipDir), each checked against its pinned SHA-256.
$tmp = Join-Path $env:TEMP ("village-coop-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory $tmp | Out-Null
try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    foreach ($f in $Files) {
        $dst = Join-Path $tmp $f.Name
        if ($ZipDir) { Copy-Item (Join-Path $ZipDir $f.Name) $dst }
        else {
            Say "Downloading $($f.Name) from REFramework's official release..."
            $ProgressPreference = "SilentlyContinue"
            Invoke-WebRequest -Uri "$Release/$($f.Name)" -OutFile $dst -UseBasicParsing
        }
        $h = (Get-FileHash $dst -Algorithm SHA256).Hash.ToLower()
        if ($h -ne $f.Sha) { Fail "$($f.Name): SHA-256 mismatch (got $h). Nothing was installed." }
        Say "  $($f.Name): SHA-256 OK"
    }

    # dinput8.dll: ours, or ask before replacing someone else's (kept as a backup)
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $dGame = Join-Path $GameDir "dinput8.dll"
    $replace = $true
    if (Test-Path $dGame) {
        $cur = (Get-FileHash $dGame -Algorithm SHA256).Hash.ToLower()
        if ($cur -eq $OurDinput) { $replace = $false; Say "REFramework (the tested version) is already installed." }
        else {
            Warn "A different dinput8.dll is already in the game folder (another REFramework version or another mod)."
            $a = Read-Host "Replace it with the tested REFramework? The old one is kept as dinput8.dll.backup (y/n)"
            if ($a -notmatch '^[yY]') { Fail "Stopped: nothing was changed." }
            Copy-Item $dGame "$dGame.backup" -Force
        }
    }
    if ($replace) {
        $zip = [IO.Compression.ZipFile]::OpenRead((Join-Path $tmp "REFramework.zip"))
        try {
            $entry = $zip.Entries | Where-Object { $_.FullName -eq "dinput8.dll" }
            if (-not $entry) { Fail "dinput8.dll not found in REFramework.zip" }
            [IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $dGame, $true)
        } finally { $zip.Dispose() }
        Say "REFramework installed (dinput8.dll)."
    }
    Expand-Archive -Path (Join-Path $tmp "csharp-api.zip") -DestinationPath $GameDir -Force
    Say "REFramework C# add-on installed."
} finally { Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue }

# The mod's files
foreach ($f in $OurFiles) {
    $src = Join-Path $Here $f
    $dst = Join-Path $GameDir $f
    New-Item -ItemType Directory -Force (Split-Path $dst) | Out-Null
    Copy-Item $src $dst -Force
}
foreach ($f in $DevFiles) { $p = Join-Path $GameDir $f; if (Test-Path $p) { Remove-Item $p; Say "Removed development tool $f" } }
Say "village-coop files installed."

# Friend's SteamID64 -> coopnet_config.json (kept on updates unless a new id is given)
$cfgPath = Join-Path $Rf "data\coopnet_config.json"
New-Item -ItemType Directory -Force (Split-Path $cfgPath) | Out-Null
$cfg = $null
if (Test-Path $cfgPath) { try { $cfg = Get-Content $cfgPath -Raw | ConvertFrom-Json } catch { $cfg = $null } }
if (-not $cfg) { $cfg = Get-Content (Join-Path $Here "reframework\data\coopnet_config.json") -Raw | ConvertFrom-Json }
if (-not $FriendId) {
    Say ""
    Say "Your friend's SteamID64 is the 17-digit number starting with 7656119 (Steam > their profile >"
    Say "the number in the profile address, or ask them: this installer shows nothing of yours)."
    Say "You can skip it: in the game's main menu, Co-op > Host a session / Find a session needs no SteamID."
    $FriendId = Read-Host "Friend's SteamID64 (Enter to keep: '$($cfg.peerSteamId)', or to skip)"
}
if ($FriendId) {
    if ($FriendId -notmatch '^7656119\d{10}$') { Fail "That doesn't look like a SteamID64 (17 digits starting with 7656119). Run Install.cmd again." }
    $cfg.peerSteamId = $FriendId
}
$cfg.mode = "steam"
[IO.File]::WriteAllText($cfgPath, ($cfg | ConvertTo-Json), (New-Object Text.UTF8Encoding $false))
$friendText = if ($cfg.peerSteamId) { "friend $($cfg.peerSteamId)" } else { "no friend set (use Co-op > sessions in the game)" }
Say "Co-op settings saved: Steam mode, $friendText."
Say ""
Say "Done. Start Resident Evil Village from Steam and load into the game (first or third person)."
Say "The first start takes a few minutes longer while REFramework sets itself up."
if (-not $NoPause) { Read-Host "Press Enter to close" | Out-Null }
