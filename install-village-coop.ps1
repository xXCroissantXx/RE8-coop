# install-village-coop.ps1: installs, updates or removes village-coop, an online co-op prototype for Resident Evil
# Village on Steam. Double-click Install.cmd / Uninstall.cmd in the unzipped folder: they run this script.
#
# What it does:
#   1. Finds Resident Evil Village in your Steam libraries (and stops while the game is running).
#   2. Takes REFramework (nightly-01480) from the bundled folder (a git checkout without it downloads it from
#      REFramework's official GitHub release) and checks each file's SHA-256. Only dinput8.dll from REFramework.zip
#      is used, plus the C# add-on (csharp-api.zip).
#   3. If the .NET 10 runtime is missing, gets Microsoft's .NET 10 installer (bundled, or downloaded from Microsoft)
#      and checks its SHA-512. Every file is checked before anything in the game folder changes.
#   4. Copies the mod's files into the game's reframework folder, removes scripts an older version had and this one
#      doesn't, and keeps your settings. Updating is the same: run the new Install.cmd over the old version.
#   5. Starts Microsoft's .NET installer when .NET 10 was missing (Windows asks for permission first).
# Nothing of the game itself is changed: the mod is a dinput8.dll and a reframework folder next to re8.exe.
#
# Options: -GameDir <folder with re8.exe>  -ZipDir <folder searched first for the REFramework / .NET files>
#          -FriendId <SteamID64, for F9 > Join a friend>  -Uninstall  -NoPause
# For the tests only: -TestNoDotnet (act as if .NET 10 were missing) and -TestDotnetExit <code> (don't start
# Microsoft's installer; act as if it had returned <code>; 0 when -TestNoDotnet comes without it), -TestSteamPath
# <folder> (Steam's folder, in place of the one in the registry).

param(
    [string]$GameDir = "",
    [string]$ZipDir = "",
    [string]$FriendId = "",
    [switch]$Uninstall,
    [switch]$NoPause,
    [switch]$TestNoDotnet,
    [int]$TestDotnetExit = -1,
    [string]$TestSteamPath = ""
)
$ErrorActionPreference = "Stop"
function Say($m) { Write-Host $m }
function Warn($m) { Write-Host $m -ForegroundColor Yellow }
function Finish($code) { if (-not $NoPause) { Read-Host "Press Enter to close" | Out-Null }; exit $code }
function Fail($m) { Write-Host $m -ForegroundColor Red; Finish 1 }
# Anything unexpected (a file another program holds, an antivirus blocking dinput8.dll, ...): say so before the window
# closes, and clean up the temp folder.
$tmp = $null
trap {
    if ($tmp) { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue }
    Write-Host "Something went wrong: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host "The installer stopped there. Run it again; if this happens again, send this message with your report."
    Finish 1
}
if ($TestNoDotnet -and $TestDotnetExit -lt 0) { $TestDotnetExit = 0 }

# Pinned REFramework (the build village-coop is tested with).
$Release = "https://github.com/praydog/REFramework-nightly/releases/download/nightly-01480-d8f215acbb7c69edfe959a8c60730f6910b12e52"
$Files = @(
    @{ Name = "REFramework.zip"; Sha = "0256d8a31f9a8fc6b31ee295ce12a3f348288d316084dd3a2e9c32cee3de9155" },
    @{ Name = "csharp-api.zip";  Sha = "326f5801cf77f33ff59cc46a58514f08748a59f11c497e42634734b678558c48" }
)
$OurDinput = "02fbd5fd044106e3bd95449d753f59682976c5173ee257f5a96314a9f9bf865b"   # dinput8.dll inside that REFramework.zip
$OldDinputs = @("cb1acc11be71184be1eb5c29ccea2db156a55eee861686b71bbc522865d2c98a")   # and of earlier versions (v0.5.19 and older: nightly-01433): updated without asking
# Microsoft's .NET 10 runtime installer (Windows x64), started when .NET 10 is missing. SHA-512 from Microsoft's
# release metadata (dotnet/core release-notes/10.0/releases.json, 10.0.15).
$Dotnet = @{
    Name = "dotnet-runtime-10.0.15-win-x64.exe"
    Url = "https://builds.dotnet.microsoft.com/dotnet/Runtime/10.0.15/dotnet-runtime-10.0.15-win-x64.exe"
    Sha512 = "c202a6721d66f49086e087a58e31c448062b0718fdd66b31807d7b2b31673adae5d3ccb36fc7451e113172ce59913d6c8034a35d5cc1cf6b079d5b544f1f425b"
}
$GameFolderName = "Resident Evil Village BIOHAZARD VILLAGE"
$Here = Split-Path -Parent $MyInvocation.MyCommand.Path
$OurFiles = @(
    "reframework\autorun\coop8_a_slots.lua",
    "reframework\autorun\coop8_ghost.lua",
    "reframework\autorun\coop8_story.lua",
    "reframework\autorun\coop8_check.lua",
    "reframework\autorun\coop8_enemies.lua",
    "reframework\autorun\coop8_world.lua",
    "reframework\autorun\coop8_gimmicks.lua",
    "reframework\autorun\coop8_revive.lua",
    "reframework\autorun\coop8_menu.lua",
    "reframework\autorun\coop8_weapons.lua",
    "reframework\autorun\coop8_hostworld.lua",
    "reframework\autorun\coop8_coopsave.lua",
    "reframework\autorun\coop8_items.lua",
    "reframework\autorun\coop8_goals.lua",
    "reframework\autorun\coop8_carry.lua",
    "reframework\autorun\coop8_mech.lua",
    "reframework\autorun\coop8_cores.lua",
    "reframework\autorun\coop8_areas.lua",
    "reframework\autorun\coop8_press.lua",
    "reframework\autorun\coop8_tough.lua",
    "reframework\autorun\coop8_hide.lua",
    "reframework\autorun\coop8_results.lua",
    "reframework\autorun\coop8_vote.lua",
    "reframework\autorun\coop8_badges.lua",
    "reframework\autorun\coop8_split.lua",
    "reframework\autorun\coop8_join.lua",
    "reframework\autorun\coop8_gamemenu.lua",
    "reframework\autorun\coop8_lobby.lua",
    "reframework\autorun\coop8_lobbyui.lua",
    "reframework\autorun\coop8_lobbyscene.lua",
    "reframework\autorun\coop8_rose.lua",
    "reframework\autorun\coop8_mercs.lua",
    "reframework\autorun\coop8_lift.lua",
    "reframework\autorun\coop8_rocket.lua",
    "reframework\autorun\coop8_blast.lua",
    "reframework\autorun\coop8_pausemenu.lua",
    "reframework\autorun\coop8_stage.lua",
    "reframework\data\coop8\view_fps.png",
    "reframework\data\coop8\view_tps.png",
    "reframework\autorun\coop8_kit.lua",
    "reframework\autorun\coop8_marker.lua",
    "reframework\autorun\coop8_pace.lua",
    "reframework\plugins\source\CoopNet.cs"
)
# Research and test tools from development builds; never part of a release (the save guard blocks saving).
$DevFiles = @("reframework\autorun\coop8_dev.lua", "reframework\autorun\coop8_probe.lua", "reframework\autorun\coop8_saveguard.lua",
              "reframework\autorun\coop8_flowtrace.lua", "reframework\data\coop8_run.lua")

function Get-ModVersion($menu) {   # the VERSION line of a coop8_menu.lua, or $null
    if (-not (Test-Path -LiteralPath $menu)) { return $null }
    $m = Select-String -LiteralPath $menu -Pattern 'local VERSION = "([0-9][0-9.]*)"' | Select-Object -First 1
    if ($m) { return $m.Matches[0].Groups[1].Value }
    return $null
}
$NewVersion = Get-ModVersion (Join-Path $Here "reframework\autorun\coop8_menu.lua")
if (-not $Uninstall) {   # the whole package next to the script: not started from inside the zip, nothing left out
    $missing = @(($OurFiles + "split-screen.ps1" + "reframework\data\coopnet_config.json") | Where-Object { -not (Test-Path -LiteralPath (Join-Path $Here $_)) })
    if (-not $NewVersion -or $missing.Count) {
        $what = if ($missing.Count) { " ($($missing[0]) is missing)" } else { "" }
        Fail "The installer's files aren't all next to it${what}: was it started from inside the zip, or not fully extracted? Unzip first: right-click the village-coop zip > Extract All... > Extract; in the window that opens, open the village-coop folder and double-click Install.cmd."
    }
    $bundledDir = Join-Path $Here "bundled"
    if (Test-Path -LiteralPath $bundledDir) {
        foreach ($f in $Files) {
            if (-not (Test-Path -LiteralPath (Join-Path $bundledDir $f.Name))) {
                Fail "bundled\$($f.Name) is missing: the zip wasn't extracted completely, or an antivirus removed it (REFramework's dinput8.dll is a common false alarm). Nothing was changed. Extract All again (and allow the file in your antivirus if it removed it), then run Install.cmd."
            }
        }
    }
}
if ($FriendId -and $FriendId -notmatch '^7656119\d{10}$') {
    Fail "-FriendId: that doesn't look like a SteamID64 (17 digits starting with 7656119). Nothing was changed."
}

function Find-Game {
    $roots = @()
    $steam = if ($TestSteamPath) { $TestSteamPath } else { (Get-ItemProperty "HKCU:\Software\Valve\Steam" -ErrorAction SilentlyContinue).SteamPath }
    if ($steam) {
        $steam = $steam -replace '/', '\'
        $roots += $steam
        $vdf = Join-Path $steam "steamapps\libraryfolders.vdf"
        if (Test-Path -LiteralPath $vdf) {
            foreach ($line in Get-Content -LiteralPath $vdf -Encoding UTF8) {   # (Steam writes it in UTF-8, no BOM)
                if ($line -match '"path"\s+"(.+)"') { $roots += ($Matches[1] -replace '\\\\', '\') }
            }
        }
    }
    foreach ($r in ($roots | Select-Object -Unique)) {
        $p = Join-Path $r "steamapps\common\$GameFolderName"
        if (Test-Path -LiteralPath (Join-Path $p "re8.exe")) { return $p }
    }
    return $null
}

if (-not $GameDir) { $GameDir = Find-Game }
if (-not $GameDir -or -not (Test-Path -LiteralPath (Join-Path $GameDir "re8.exe"))) {
    Fail "Resident Evil Village (Steam) was not found. Is it installed through Steam? (You can also run: install-village-coop.ps1 -GameDir `"<folder with re8.exe>`")"
}
Say "Resident Evil Village found: $GameDir"
$exeHere = (Resolve-Path -LiteralPath (Join-Path $GameDir "re8.exe")).Path
# (a re8 whose path can't be read - the game run as administrator - counts as this one)
$running = Get-Process re8 -ErrorAction SilentlyContinue | Where-Object { -not $_.Path -or ($_.Path -ieq $exeHere) }
if ($running) { Fail "Resident Evil Village is running. Close the game and run this again." }

$Rf = Join-Path $GameDir "reframework"
$Autorun = Join-Path $Rf "autorun"
$VersionFile = Join-Path $Rf "data\village-coop-version.txt"
$Helper = "reframework\village-coop\split-screen.ps1"      # split screen: the game starts it when a player on this PC is added in the lobby
$OurNames = $OurFiles | ForEach-Object { Split-Path $_ -Leaf }
function Remove-OldScripts {   # coop8_*.lua this version doesn't have: left by older versions
    foreach ($o in @(Get-ChildItem -LiteralPath $Autorun -Filter "coop8_*.lua" -File -ErrorAction SilentlyContinue)) {
        if ($o.Extension -eq ".lua" -and $OurNames -notcontains $o.Name) {
            Remove-Item -LiteralPath $o.FullName -Force
            Say "Removed old reframework\autorun\$($o.Name)"
        }
    }
}

if ($Uninstall) {
    # player 2's copy of the game (split screen's, beside the game) first: its script knows it, and stops while it runs
    $split = Join-Path $Here "split-screen.ps1"
    if (-not (Test-Path -LiteralPath $split)) { $split = Join-Path $GameDir $Helper }
    if (Test-Path -LiteralPath $split) {
        $said = @(& powershell -NoProfile -ExecutionPolicy Bypass -File $split -Do remove -GameDir $GameDir)
        if ($LASTEXITCODE -ne 0) { Fail "$($said -join ' ') Nothing was removed." }
        foreach ($l in $said) { Say $l }
    }
    $d = Join-Path $GameDir "dinput8.dll"
    if (Test-Path -LiteralPath $d) {
        if ((Get-FileHash -LiteralPath $d -Algorithm SHA256).Hash.ToLower() -in (@($OurDinput) + $OldDinputs)) { Remove-Item -LiteralPath $d; Say "Removed REFramework's dinput8.dll." }
        else { Warn "dinput8.dll is not the one this installer puts there (another mod?): left alone." }
    }
    foreach ($f in $OurFiles + $DevFiles + $Helper + "reframework\data\village-coop-version.txt") {
        $p = Join-Path $GameDir $f
        if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Force; Say "Removed $f" }
    }
    $hd = Split-Path (Join-Path $GameDir $Helper)
    if ((Test-Path -LiteralPath $hd) -and -not @(Get-ChildItem -LiteralPath $hd -Force).Count) { Remove-Item -LiteralPath $hd }
    Remove-OldScripts
    $baks = @(Get-ChildItem -LiteralPath $GameDir -Filter "dinput8.dll.backup*" -File -ErrorAction SilentlyContinue | Sort-Object Name | ForEach-Object { $_.Name })
    if ($baks.Count -gt 0) { Say "Kept from before: $($baks -join ', ') (the dinput8.dll files this installer replaced). Rename one to dinput8.dll to use it again." }
    Say "village-coop is off. Your settings and the reframework folder are left in place (it does nothing without dinput8.dll); delete it if you like."
    Say "Microsoft .NET stays installed (other programs may use it; Windows Settings > Apps removes it)."
    Finish 0
}

# Installing, updating or reinstalling?
$oldVersion = $null
if (Test-Path -LiteralPath $VersionFile) {
    $v = ([string](Get-Content -LiteralPath $VersionFile -Raw -ErrorAction SilentlyContinue)).Trim()
    if ($v -match '^[0-9][0-9.]*$') { $oldVersion = $v }
}
if (-not $oldVersion) { $oldVersion = Get-ModVersion (Join-Path $Autorun "coop8_menu.lua") }
$hadMod = [bool](Get-ChildItem -LiteralPath $Autorun -Filter "coop8_*.lua" -File -ErrorAction SilentlyContinue)
if ($oldVersion -and $oldVersion -eq $NewVersion) { Say "Reinstalling village-coop v$NewVersion" }
elseif ($oldVersion) { Say "Updating village-coop v$oldVersion -> v$NewVersion" }
elseif ($hadMod) { Say "Updating village-coop (older version) -> v$NewVersion" }
else { Say "Installing village-coop v$NewVersion" }

$pf = if ($env:ProgramW6432) { $env:ProgramW6432 } else { $env:ProgramFiles }
function Test-Dotnet10 {   # REFramework's C# add-on compiles the network plugin with the .NET 10 runtime
    if ($TestNoDotnet) { return $false }
    if (Get-ChildItem -LiteralPath (Join-Path $pf "dotnet\shared\Microsoft.NETCore.App") -Directory -Filter "10.*" -ErrorAction SilentlyContinue) { return $true }
    try { return [bool]((& dotnet --list-runtimes 2>$null) -match '^Microsoft\.NETCore\.App 10\.') } catch { return $false }
}
function Set-Field($o, $name, $value) {
    if ($o.PSObject.Properties[$name]) { $o.$name = $value } else { $o | Add-Member -NotePropertyName $name -NotePropertyValue $value }
}

$tmp = Join-Path $env:TEMP ("village-coop-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory $tmp | Out-Null
$netOk = $true
try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $Bundled = Join-Path $Here "bundled"
    function Get-Pinned($name, $url, $algo, $want) {
        # -ZipDir first, then bundled\, then the official download. The copy in the temp folder is checked and used.
        $dst = Join-Path $tmp $name
        $src = $null
        foreach ($dir in @($ZipDir, $Bundled)) {
            if ($dir -and (Test-Path -LiteralPath (Join-Path $dir $name))) { $src = Join-Path $dir $name; break }
        }
        if ($src) { Copy-Item -LiteralPath $src -Destination $dst }
        else {
            Say "Downloading $name ..."
            $ProgressPreference = "SilentlyContinue"
            try { Invoke-WebRequest -Uri $url -OutFile $dst -UseBasicParsing }
            catch {
                $hint = if ($name -eq $Dotnet.Name) { " Or install '.NET Runtime 10' (Windows x64) yourself from https://dotnet.microsoft.com/download/dotnet/10.0, then run Install.cmd again." } else { "" }
                Fail "Downloading $name failed (internet connection?). Nothing was changed; run Install.cmd again.$hint"
            }
        }
        $h = (Get-FileHash -LiteralPath $dst -Algorithm $algo).Hash.ToLower()
        if ($h -ne $want) {
            Remove-Item -LiteralPath $dst -Force
            if ($src) { Fail "$src is damaged (its $algo doesn't match the published one). Nothing was changed: download village-coop again, Extract All, and run Install.cmd." }
            Fail "$name was damaged on the way (its $algo doesn't match the published one). Nothing was changed: run Install.cmd again."
        }
        Say "  ${name}: $algo OK"
        return $dst
    }

    $refZip = Get-Pinned $Files[0].Name "$Release/$($Files[0].Name)" "SHA256" $Files[0].Sha
    $csZip = Get-Pinned $Files[1].Name "$Release/$($Files[1].Name)" "SHA256" $Files[1].Sha
    $needNet = -not (Test-Dotnet10)
    if ($needNet) {
        Say ".NET 10 runtime: not found. Getting Microsoft's .NET 10 installer."
        $netExe = Get-Pinned $Dotnet.Name $Dotnet.Url "SHA512" $Dotnet.Sha512
    } else { Say ".NET 10 runtime: found." }

    # dinput8.dll: ours, or ask before replacing someone else's (kept as a backup)
    $dGame = Join-Path $GameDir "dinput8.dll"
    $replace = $true
    if (Test-Path -LiteralPath $dGame) {
        $cur = (Get-FileHash -LiteralPath $dGame -Algorithm SHA256).Hash.ToLower()
        if ($cur -eq $OurDinput) { $replace = $false; Say "REFramework (the tested version) is already installed." }
        elseif ($cur -in $OldDinputs) { Say "Updating REFramework (an earlier village-coop's version is installed)." }
        else {
            # (an earlier backup is never overwritten: the next free name, dinput8.dll.backup2, 3...)
            $bak = "$dGame.backup"; $n = 2
            while (Test-Path -LiteralPath $bak) { $bak = "$dGame.backup$n"; $n++ }
            $bakName = Split-Path $bak -Leaf
            Warn "A different dinput8.dll is already in the game folder (another REFramework version or another mod)."
            $a = Read-Host "Replace it with the tested REFramework? The old one is kept as $bakName (y/n)"
            if ([string]$a -notmatch '^[yY]') { Fail "Stopped: nothing was changed." }   # no answer (closed input) = no
            Copy-Item -LiteralPath $dGame -Destination $bak
            Say "The old dinput8.dll is kept as $bakName."
        }
    }
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    if ($replace) {
        $zip = [IO.Compression.ZipFile]::OpenRead($refZip)
        try {
            $entry = $zip.Entries | Where-Object { $_.FullName -eq "dinput8.dll" }
            if (-not $entry) { Fail "dinput8.dll not found in REFramework.zip" }
            [IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $dGame, $true)
        } finally { $zip.Dispose() }
        Say "REFramework installed (dinput8.dll)."
    }
    Expand-Archive -LiteralPath $csZip -DestinationPath $GameDir -Force
    Say "REFramework C# add-on installed."
    # The add-on's console window stays hidden unless the player has switched it on (REFramework menu (Insert) >
    # REFramework.NET > Show Console Window saves this file): it isn't needed to play, and closing it closes the game.
    $netSettings = Join-Path $Rf "plugins\REFramework.NET.settings.json"
    if (-not (Test-Path -LiteralPath $netSettings)) {
        [IO.File]::WriteAllText($netSettings, '{"ShowConsole":false}')
        Say "Its console window is set to stay hidden (Insert > REFramework.NET > Show Console Window shows it)."
    }

    # The mod's files; older versions' leftovers and development tools go
    foreach ($f in $OurFiles) {
        $dst = Join-Path $GameDir $f
        [IO.Directory]::CreateDirectory((Split-Path $dst)) | Out-Null
        Copy-Item -LiteralPath (Join-Path $Here $f) -Destination $dst -Force
    }
    $dst = Join-Path $GameDir $Helper
    [IO.Directory]::CreateDirectory((Split-Path $dst)) | Out-Null
    Copy-Item -LiteralPath (Join-Path $Here "split-screen.ps1") -Destination $dst -Force
    foreach ($f in $DevFiles) { $p = Join-Path $GameDir $f; if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Force; Say "Removed development tool $f" } }
    Remove-OldScripts
    Say "village-coop files installed."

    # Settings: kept as they are (Steam mode); the default ones only when there are none yet
    $cfgPath = Join-Path $Rf "data\coopnet_config.json"
    [IO.Directory]::CreateDirectory((Split-Path $cfgPath)) | Out-Null
    $cfg = $null
    if (Test-Path -LiteralPath $cfgPath) { try { $cfg = Get-Content -LiteralPath $cfgPath -Raw | ConvertFrom-Json } catch { $cfg = $null } }
    $kept = [bool]$cfg
    if (-not $cfg) { $cfg = Get-Content -LiteralPath (Join-Path $Here "reframework\data\coopnet_config.json") -Raw | ConvertFrom-Json }
    if ($FriendId) { Set-Field $cfg "peerSteamId" $FriendId }
    Set-Field $cfg "mode" "steam"
    $utf8 = New-Object Text.UTF8Encoding $false
    [IO.File]::WriteAllText($cfgPath, ($cfg | ConvertTo-Json), $utf8)
    [IO.File]::WriteAllText($VersionFile, $NewVersion, $utf8)
    $friendText = if ($cfg.peerSteamId) { "friend $($cfg.peerSteamId) (F9 > Join a friend)" } else { "no friend's SteamID set (sessions need none)" }
    Say ("Co-op settings " + $(if ($kept) { "kept" } else { "saved" }) + ": Steam mode, $friendText.")

    # .NET 10: Microsoft's installer, after the mod (a declined prompt or a failure leaves the mod installed)
    if ($needNet) {
        Say ""
        Say "Microsoft .NET is Microsoft's software, under Microsoft's licence terms (the Microsoft .NET Library License)."
        Say "Starting Microsoft's .NET 10 installer: Windows asks for permission. Yes installs it (accepting those terms), No skips it."
        $code = $null
        if ($TestDotnetExit -ge 0) { $code = $TestDotnetExit }
        else {
            try {
                Unblock-File -LiteralPath $netExe -ErrorAction SilentlyContinue
                $p = Start-Process -FilePath $netExe -ArgumentList "/install", "/passive", "/norestart" -Verb RunAs -Wait -PassThru
                $code = $p.ExitCode
            } catch { $code = 1223 }   # the permission prompt was declined
        }
        $netOk = $code -in 0, 3010, 1641
        if (-not $netOk -and $TestDotnetExit -lt 0) { $netOk = Test-Dotnet10 }
        $get = "install '.NET Runtime 10' (Windows x64) from https://dotnet.microsoft.com/download/dotnet/10.0"
        if ($netOk) {
            Say ".NET 10 runtime installed."
            if ($code -in 3010, 1641) { Warn "Windows wants a restart to finish installing .NET: restart the PC before starting the game." }
        }
        elseif ($code -in 1602, 1223) { Warn ".NET 10 was not installed (cancelled). village-coop is installed, but its network part needs .NET 10: run Install.cmd again and click Yes, or $get." }
        elseif ($code -eq 1618) { Warn "Another installation is running (Windows Update?), so .NET 10 was not installed. village-coop is installed: run Install.cmd again in a few minutes." }
        else { Warn "Microsoft's .NET installer stopped (code $code), so .NET 10 is still missing. village-coop is installed, but its network part needs .NET 10: run Install.cmd again, or $get." }
    }
} finally { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue }

Say ""
Say "Done: village-coop v$NewVersion. Start Resident Evil Village from Steam and load into the game (first or third person)."
Say "The first start takes a few minutes longer while REFramework sets itself up."
Say "In the main menu, pick Co-op to host or join a session; in the game, F9 opens the co-op menu."
if (-not $netOk) { Warn "Remember: .NET 10 is still missing (see above): run Install.cmd again." }
Finish 0
