# split-screen.ps1: village-coop's helper for split screen (a second player on this PC, added in the Co-op lobby).
#
# Player 1's game starts it, hidden, and it ends with that game. The two pass each other notes in the game's reframework\data folder:
# coop8_split_want.txt (what player 1 asked for) and coop8_split_helper.txt (what the helper is doing). It:
#   1. Makes (the first time) or updates a private copy of the game for player 2, beside the game: "... - split screen player 2". The game's big
#      files are hard links, so they take no extra space; the settings and the reframework folder are real copies, about 250 MB. The copy has a
#      marker file, village-coop-split-copy.txt: a folder without it is never touched.
#   2. The first time, gives player 2 the settings and unlocks from player 1's saves (one file, into player 2's own save folder,
#      win64_save_split2) and tells Steam about it, or the game wouldn't see it.
#   3. Starts and closes player 2's game, and puts both games' windows in their halves.
# Player 1's game is never started, closed or changed, and its folder and normal saves (win64_save) are only read.
#
# The copy rules, the windows' places and handing copied saves to Steam are done as in kingkiller1195's re7mp
# (github.com/kingkiller1195/re7mp, MIT; see THIRD-PARTY.txt).
#
# -Do serve -GameDir <folder with re8.exe> -GamePid <player 1's game>: the helper. -Do remove: takes player 2's copy away (Uninstall.cmd).
# For the tests: -Do <prepare|saves|check|steam|rects|name|user>, -Inputs, -Layout, -Bounds, -Name, -TestRemote <folder> (in place of Steam's
# folder with the saves: Steam is then never told anything), -TestFacts <what is there, in place of looking>. -Bounds @<file>: read again and again.

param(
    [string]$Do = "",
    [string]$GameDir = "",
    [int]$GamePid = 0,
    [string]$Inputs = "keyboard,pad",
    [string]$Layout = "stacked",
    [string]$Bounds = "",
    [string]$Name = "",
    [string]$TestRemote = "",
    [string]$TestFacts = "",
    [string]$TestSteamPath = ""
)
$ErrorActionPreference = "Stop"
$GameFolderName = "Resident Evil Village BIOHAZARD VILLAGE"
$AppId = "1196590"
$Marker = "village-coop-split-copy.txt"
$Manifest = "village-coop-split-files.txt"
$SteamList = "village-coop-split-steam.txt"        # copied saves Steam hasn't been told about yet
$OwnerFile = "village-coop-split-account.txt"     # whose saves (Steam account number) the mod's notes in this copy belong to
$Utf8 = New-Object Text.UTF8Encoding $false
# A plain sentence for the player: shown as it is
class SplitError : Exception { SplitError([string]$m) : base($m) {} }
function Stop-With($m) { throw [SplitError]::new($m) }

Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
public static class SplitFiles
{
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)] static extern bool CreateHardLinkW(string link, string file, IntPtr sec);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)] static extern IntPtr CreateFileW(string n, uint acc, uint share, IntPtr sec, uint disp, uint flags, IntPtr t);
    [DllImport("kernel32.dll", SetLastError = true)] static extern bool CloseHandle(IntPtr h);
    [StructLayout(LayoutKind.Sequential)] struct Info { public uint attr; public long c, a, w; public uint vol, sizeHigh, sizeLow, links, idHigh, idLow; }
    [DllImport("kernel32.dll", SetLastError = true)] static extern bool GetFileInformationByHandle(IntPtr h, out Info i);
    static bool Id(string p, out Info i)
    {
        i = new Info();
        IntPtr h = CreateFileW(p, 0, 7, IntPtr.Zero, 3, 0x02000000, IntPtr.Zero);
        if (h == new IntPtr(-1)) return false;
        try { return GetFileInformationByHandle(h, out i); } finally { CloseHandle(h); }
    }
    public static bool Same(string a, string b)
    {
        Info x, y;
        return Id(a, out x) && Id(b, out y) && x.vol == y.vol && x.idHigh == y.idHigh && x.idLow == y.idLow;
    }
    public static int Link(string link, string file) { return CreateHardLinkW(link, file, IntPtr.Zero) ? 0 : Marshal.GetLastWin32Error(); }
    // every file below dir, as paths relative to it. follow: also into linked folders (only ever for reading)
    public static List<string> Walk(string dir, bool follow)
    {
        var o = new List<string>();
        Walk(new DirectoryInfo(dir), "", follow, o, 0);
        return o;
    }
    static void Walk(DirectoryInfo d, string rel, bool follow, List<string> o, int deep)
    {
        if (!d.Exists || deep > 40) return;
        foreach (var f in d.GetFiles()) o.Add(rel + f.Name);
        foreach (var s in d.GetDirectories())
            if (follow || (s.Attributes & FileAttributes.ReparsePoint) == 0) Walk(s, rel + s.Name + "\\", follow, o, deep + 1);
    }
}
'@

# ---- where things are ------------------------------------------------------------------------------------------------
function Get-SteamPath {
    if ($TestSteamPath) { return $TestSteamPath }
    $p = (Get-ItemProperty "HKCU:\Software\Valve\Steam" -ErrorAction SilentlyContinue).SteamPath
    if ($p) { return ($p -replace '/', '\') }
    return $null
}
function Find-Game {
    $steam = Get-SteamPath
    if (-not $steam) { return $null }
    $roots = @($steam)
    $vdf = Join-Path $steam "steamapps\libraryfolders.vdf"
    if (Test-Path -LiteralPath $vdf) {
        foreach ($line in Get-Content -LiteralPath $vdf -Encoding UTF8) { if ($line -match '"path"\s+"(.+)"') { $roots += ($Matches[1] -replace '\\\\', '\') } }
    }
    foreach ($r in ($roots | Select-Object -Unique)) {
        $p = Join-Path $r "steamapps\common\$GameFolderName"
        if (Test-Path -LiteralPath (Join-Path $p "re8.exe")) { return $p }
    }
    return $null
}
# (Windows' registry gives a number above 2^31 as a negative one)
function Get-UserNumber($v) { return ([int64]$v -band 0xFFFFFFFFL) }
function Get-CopyDir($n) { return (Join-Path (Split-Path -Parent $script:Game) "$(Split-Path -Leaf $script:Game) - split screen player $n") }
# What is there and possible now: steam, user (the signed-in account's number), links
function Get-Facts {
    $f = @{ steam = 0; user = 0; links = 1 }
    if ($TestFacts) { foreach ($kv in $TestFacts.Split(';')) { $k, $v = $kv.Split('='); $f[$k] = [int64]$v }; return $f }
    $ap = Get-ItemProperty "HKCU:\Software\Valve\Steam\ActiveProcess" -ErrorAction SilentlyContinue
    if ($ap -and $ap.pid -and (Get-Process -Id $ap.pid -ErrorAction SilentlyContinue)) { $f.steam = 1; $f.user = Get-UserNumber $ap.ActiveUser }
    $root = [IO.Path]::GetPathRoot($script:Game)
    if ($root -match '^[A-Za-z]:') { $f.links = [int]((New-Object IO.DriveInfo $root).DriveFormat -eq "NTFS") } else { $f.links = 0 }
    return $f
}
function Get-Second {      # player 2's game, if it's open
    $exe = Join-Path (Get-CopyDir 2) "re8.exe"
    return (Get-Process re8 -ErrorAction SilentlyContinue | Where-Object { $_.Path -and $_.Path -ieq $exe } | Select-Object -First 1)
}
function Get-Remote {      # Steam's folder with this game's saves, for the account signed in
    if ($TestRemote) { return $TestRemote }
    $steam = Get-SteamPath; $f = Get-Facts
    if (-not $steam -or -not $f.steam -or -not $f.user) { Stop-With "Steam isn't running, or nobody is signed in to it." }
    return (Join-Path $steam "userdata\$($f.user)\$AppId\remote")
}
function Test-Ours($dir, $n) {
    $m = Join-Path $dir $Marker
    return (Test-Path -LiteralPath $m) -and ([IO.File]::ReadAllText($m).Trim() -eq "player=$n")
}

# ---- can it start? ---------------------------------------------------------------------------------------------------
function Test-Ready($inputs) {      # stops with a sentence when player 2 can't be added now
    $f = Get-Facts
    if (-not $f.steam) { Stop-With "Steam isn't running. Start it, and add player 2 again." }
    if (-not $f.user) { Stop-With "Steam is running, but nobody is signed in to it." }
    if (-not $f.links) { Stop-With "The game is on a drive that can't share files between copies (it needs NTFS). Steam can move the game to another drive." }
    if (@($inputs | Where-Object { $_ -eq "keyboard" }).Count -gt 1) { Stop-With "Only one player can use the keyboard and mouse." }
}

# ---- the copies ------------------------------------------------------------------------------------------------------
# Never taken over: what a running game leaves behind, and other installs' leftovers
$SkipFiles = '^(re2_framework_log.*|reframework_crash.*|reframework_accessed_files\.txt|reframework_loose_files\.txt|.*\.dmp|.*\.mdmp|dinput8\.dll\.backup\d*|steam_appid\.txt|village-coop-split-.*)$'
# The copy's own from its first start on: settings outside reframework\, which the game, REFramework or another mod may write (a link
# would write into the real game folder)
$OwnFiles = '\.(ini|txt|cache|json|cfg|log|toml|xml)$'
# The mod's notes that belong to player 2's saves
$SaveNotes = '^coop8_(kit.*|coopsaves.*|coopsave_.*|hostworld|place)\.(txt|json)$'

# A name taken away. A link shares "read-only" with the real game's file, which gets it back
function Remove-Name($p, $real) {
    $i = New-Object IO.FileInfo $p
    if (-not $i.Exists) { return }
    $back = $i.IsReadOnly -and $real -and [SplitFiles]::Same($p, $real)
    if ($i.IsReadOnly) { $i.IsReadOnly = $false }
    try { [IO.File]::Delete($p) } finally { if ($back) { (New-Object IO.FileInfo $real).IsReadOnly = $true } }
}
function Copy-Own($from, $to) {      # a file of the copy's own: never written through a link, and it can be written later
    [IO.Directory]::CreateDirectory((Split-Path -Parent $to)) | Out-Null
    if ([SplitFiles]::Same($from, $to)) { Remove-Name $to $from }
    Set-Writable $to
    [IO.File]::Copy($from, $to, $true)
    Set-Writable $to
}
function Set-Writable($p) { $i = New-Object IO.FileInfo $p; if ($i.Exists -and $i.IsReadOnly) { $i.IsReadOnly = $false } }
function Copy-Same($from, $to) {      # copied when it isn't the same already (size and time)
    $a = New-Object IO.FileInfo $from; $b = New-Object IO.FileInfo $to
    if ($b.Exists -and $a.Length -eq $b.Length -and $a.LastWriteTimeUtc -eq $b.LastWriteTimeUtc -and -not [SplitFiles]::Same($from, $to)) { return }
    Copy-Own $from $to
}
function Set-IniKeys($path, $want) {      # $want: section -> key -> value; everything else in the file stays
    $lines = New-Object Collections.Generic.List[string]
    if (Test-Path -LiteralPath $path) { $lines.AddRange([string[]][IO.File]::ReadAllLines($path)) }
    foreach ($sec in $want.Keys) {
        $at = $lines.FindIndex([Predicate[string]] { param($l) $l.Trim() -eq "[$sec]" })
        if ($at -lt 0) { $lines.Add("[$sec]"); $at = $lines.Count - 1 }
        foreach ($k in $want[$sec].Keys) {
            $i = $at + 1; $found = $false
            while ($i -lt $lines.Count -and -not $lines[$i].TrimStart().StartsWith("[")) {
                if ($lines[$i] -match "^\s*$([regex]::Escape($k))\s*=") { $lines[$i] = "$k=$($want[$sec][$k])"; $found = $true; break }
                $i++
            }
            if (-not $found) { $lines.Insert($at + 1, "$k=$($want[$sec][$k])") }
        }
    }
    Set-Writable $path
    [IO.File]::WriteAllText($path, (($lines -join "`r`n") + "`r`n"), $Utf8)
}
function Update-Copy($n) {
    $src = $script:Game; $dst = Get-CopyDir $n
    if ((Test-Path -LiteralPath $dst) -and -not (Test-Ours $dst $n)) {
        if (@(Get-ChildItem -LiteralPath $dst -Force).Count) {
            Stop-With "There is already a folder named `"$(Split-Path -Leaf $dst)`" that isn't village-coop's (player $n's copy goes there). Rename or move it."
        }
    }
    [IO.Directory]::CreateDirectory($dst) | Out-Null
    [IO.File]::WriteAllText((Join-Path $dst $Marker), "player=$n`r`n", $Utf8)
    $data = Join-Path $dst "reframework\data"
    [IO.Directory]::CreateDirectory($data) | Out-Null
    [IO.File]::WriteAllText((Join-Path $data "coop8_split_copy.txt"), "player=$n`n", $Utf8)

    $now = New-Object Collections.Generic.List[string]
    $i = 0
    # re8.exe comes last: a copy that broke off has no game to open yet (it would use the normal saves)
    $all = @([SplitFiles]::Walk($src, $true) | Where-Object { $_ -ne "re8.exe" }) + "re8.exe"
    foreach ($f in $all) {
        if ($script:Pump -and (++$i % 25) -eq 0) { & $script:Pump }
        $leaf = Split-Path -Leaf $f; $top = $f -notmatch '\\'
        if (($top -and $leaf -match $SkipFiles) -or $f -match '^(_storage_|reframework\\village-coop)\\') { continue }      # (the second: this helper itself)
        $from = Join-Path $src $f; $to = Join-Path $dst $f
        if ($f -notmatch '^reframework\\' -and $f -match $OwnFiles) {
            if (-not (Test-Path -LiteralPath $to) -or [SplitFiles]::Same($from, $to)) { Copy-Same $from $to }
        } elseif ($f -match '^reframework\\data\\') {
            $d = $f.Substring(17)
            if ($d -match '^coop8\\' -or $d -eq "village-coop-version.txt") { Copy-Same $from $to; $now.Add($f) }
            elseif ($d -eq "coop8_menu.json" -or $d -notmatch '^(coop8|coopnet|village-coop|save_backups)') {      # (the player's own settings, other mods' too: once)
                if (-not (Test-Path -LiteralPath $to)) { Copy-Same $from $to }
            }
        } elseif ($f -match '^reframework\\') { Copy-Same $from $to; $now.Add($f) }
        else {
            $now.Add($f)
            if ([SplitFiles]::Same($from, $to)) { continue }
            [IO.Directory]::CreateDirectory((Split-Path -Parent $to)) | Out-Null
            Remove-Name $to $null
            $err = [SplitFiles]::Link($to, $from)
            if ($err -ne 0) {      # (a file linked in from another drive: a small one is copied)
                if ((New-Object IO.FileInfo $from).Length -gt 300MB) { Stop-With "Windows couldn't link $leaf into player $n's copy (error $err). The game's drive must be NTFS." }
                Copy-Same $from $to
            }
        }
    }
    # what an earlier start put here and the game or the mod no longer has
    $list = Join-Path $dst $Manifest
    if (Test-Path -LiteralPath $list) {
        $have = New-Object 'Collections.Generic.HashSet[string]' ([string[]]$now), ([StringComparer]::OrdinalIgnoreCase)
        foreach ($f in [IO.File]::ReadAllLines($list)) {
            if (-not $f -or $f -match '(^|\\)\.\.(\\|$)|:|^\\' -or $have.Contains($f)) { continue }
            $p = Join-Path $dst $f
            Remove-Name $p $null
        }
    }
    [IO.File]::WriteAllLines($list, $now, $Utf8)

    [IO.File]::WriteAllText((Join-Path $dst "steam_appid.txt"), $AppId, $Utf8)
    Set-IniKeys (Join-Path $dst "config.ini") ([ordered]@{ AppRenderConfig = [ordered]@{ HDRMode = "false" }; RenderConfig = [ordered]@{ WindowMode = "Normal"; VSync = "false" } })
    # REFramework's own window closed at the start: it would take the keyboard
    $fw = Join-Path $dst "re2_fw_config.txt"
    $lines = @(if (Test-Path -LiteralPath $fw) { [IO.File]::ReadAllLines($fw) | Where-Object { $_ -notmatch '^REFrameworkConfig_(MenuOpen|RememberMenuState)=' } })
    Set-Writable $fw
    [IO.File]::WriteAllText($fw, (($lines + "REFrameworkConfig_MenuOpen=false" + "REFrameworkConfig_RememberMenuState=true") -join "`n") + "`n", $Utf8)
    $net = [ordered]@{ mode = "local"; localPlayer = $n; sendHz = 30; steamChannel = 7 }
    [IO.File]::WriteAllText((Join-Path $data "coopnet_config.json"), ($net | ConvertTo-Json), $Utf8)
}

# ---- the saves -------------------------------------------------------------------------------------------------------
function Test-SteamName($s) { return $s -cmatch '\Awin64_save_split2/data\d{2,3}(-1|Slot)?\.bin\z' }
function Get-Notes($n) { return @(Get-ChildItem -LiteralPath (Join-Path (Get-CopyDir $n) "reframework\data") -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -match $SaveNotes }) }
# The notes lie in the copy, the saves in the Steam account's folder: when another account signs in, the notes are put away for the first
# one and its own come back. (Every step can be done again: the owner is written only when all are put away.)
function Switch-Notes($n) {
    $user = [string](Get-Facts).user; $dir = Get-CopyDir $n; $own = Join-Path $dir $OwnerFile
    $data = Join-Path $dir "reframework\data"; $kept = Join-Path $data "coop8_split_accounts"
    $was = if (Test-Path -LiteralPath $own) { [IO.File]::ReadAllText($own).Trim() } else { "" }
    if ($was -ne $user) {
        if ($was -match '^\d+$') {
            foreach ($f in Get-Notes $n) {
                $to = Join-Path $kept $was; [IO.Directory]::CreateDirectory($to) | Out-Null
                [IO.File]::Copy($f.FullName, (Join-Path $to $f.Name), $true); [IO.File]::Delete($f.FullName)
            }
        }
        [IO.File]::WriteAllText($own, $user, $Utf8)
    }
    $mine = Join-Path $kept $user
    if (Test-Path -LiteralPath $mine) {
        foreach ($f in Get-ChildItem -LiteralPath $mine -File) {
            if ($f.Name -notmatch $SaveNotes) { continue }
            [IO.File]::Copy($f.FullName, (Join-Path $data $f.Name), $true); [IO.File]::Delete($f.FullName)
        }
    }
}
# Player 2 begins with player 1's settings and unlocks (the system file), once; everything else is their own from the start
function Copy-Saves {
    if (Get-Second) { Stop-With "Player 2's game is still open." }
    $remote = Get-Remote; $to = Join-Path $remote "win64_save_split2"; $sys = Join-Path $remote "win64_save\data00-1.bin"
    Switch-Notes 2
    if ((Test-Path -LiteralPath $to) -and @(Get-ChildItem -LiteralPath $to -Filter "data*.bin" -File).Count) { return }
    if (-not (Test-Path -LiteralPath $sys)) { return }
    [IO.Directory]::CreateDirectory($to) | Out-Null
    # (Steam's list first, and the file under another name until it's whole: broken off, the next start does it again)
    [IO.File]::WriteAllText((Join-Path (Get-CopyDir 2) $SteamList), "+win64_save_split2/data00-1.bin`n", $Utf8)
    $new = Join-Path $to "new-00-1.tmp"
    Copy-Own $sys $new; [IO.File]::Move($new, (Join-Path $to "data00-1.bin"))
}
# The game lists what Steam knows, not what is on the disk: the copied file is given to Steam once, the same bytes. In a process of its
# own, so that it lets go of Steam again. Only names in player 2's folder ever go there.
function Register-SteamFiles {
    if ($TestRemote) { return }
    $list = Join-Path (Get-CopyDir 2) $SteamList
    if (-not (Test-Path -LiteralPath $list)) { return }
    $p = Start-Process powershell -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Do steam -GameDir `"$script:Game`"" -WindowStyle Hidden -PassThru
    for ($i = 0; $i -lt 600 -and -not $p.WaitForExit(100); $i++) { if ($script:Pump) { & $script:Pump } }
    if (-not $p.HasExited) { $p.Kill(); Stop-With "Steam didn't answer about player 2's saves. Restarting Steam may help." }
    if (Test-Path -LiteralPath $list) { Stop-With "Steam didn't take player 2's saves. Restarting Steam may help." }
}
function Invoke-SteamFiles {      # (in that process)
    if (Get-Second) { exit 1 }
    $list = Join-Path (Get-CopyDir 2) $SteamList; $remote = Get-Remote
    $env:SteamAppId = $AppId; $env:SteamGameId = $AppId
    $dll = (Join-Path (Get-CopyDir 2) "steam_api64.dll")
    Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
using System.Text;
public static class SplitSteam
{
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern IntPtr LoadLibraryW(string p);
    const string D = "steam_api64";
    [DllImport(D, CallingConvention = CallingConvention.Cdecl)] [return: MarshalAs(UnmanagedType.I1)] static extern bool SteamAPI_Init();
    [DllImport(D, CallingConvention = CallingConvention.Cdecl)] static extern void SteamAPI_Shutdown();
    [DllImport(D, CallingConvention = CallingConvention.Cdecl)] static extern int SteamAPI_GetHSteamUser();
    [DllImport(D, CallingConvention = CallingConvention.Cdecl)] static extern IntPtr SteamInternal_FindOrCreateUserInterface(int user, [MarshalAs(UnmanagedType.LPStr)] string v);
    [DllImport(D, CallingConvention = CallingConvention.Cdecl)] [return: MarshalAs(UnmanagedType.I1)] static extern bool SteamAPI_ISteamRemoteStorage_FileWrite(IntPtr s, byte[] name, byte[] data, int n);
    [DllImport(D, CallingConvention = CallingConvention.Cdecl)] [return: MarshalAs(UnmanagedType.I1)] static extern bool SteamAPI_ISteamRemoteStorage_FileDelete(IntPtr s, byte[] name);
    static IntPtr s_rs;
    public static bool Open(string dll)
    {
        if (LoadLibraryW(dll) == IntPtr.Zero || !SteamAPI_Init()) return false;
        s_rs = SteamInternal_FindOrCreateUserInterface(SteamAPI_GetHSteamUser(), "STEAMREMOTESTORAGE_INTERFACE_VERSION014");
        return s_rs != IntPtr.Zero;
    }
    static byte[] Z(string s) { return Encoding.UTF8.GetBytes(s + "\0"); }
    public static bool Write(string name, byte[] b) { return SteamAPI_ISteamRemoteStorage_FileWrite(s_rs, Z(name), b, b.Length); }
    public static bool Delete(string name) { return SteamAPI_ISteamRemoteStorage_FileDelete(s_rs, Z(name)); }
    public static void Close() { SteamAPI_Shutdown(); }
}
'@
    if (-not [SplitSteam]::Open($dll)) { exit 2 }
    $ok = $true
    try {
        foreach ($line in ([IO.File]::ReadAllLines($list) | Select-Object -Unique)) {
            if ($line.Length -lt 2) { continue }
            $n = $line.Substring(1)
            if (-not (Test-SteamName $n)) { continue }
            $p = Join-Path $remote ($n -replace '/', '\')
            if (Test-Path -LiteralPath $p) { if (-not [SplitSteam]::Write($n, [IO.File]::ReadAllBytes($p))) { $ok = $false } }
            elseif ($line[0] -eq '-') { [SplitSteam]::Delete($n) | Out-Null }
        }
    } finally { [SplitSteam]::Close() }
    if (-not $ok) { exit 3 }
    Remove-Item -LiteralPath $list -Force
}

# ---- taking the copies away (Uninstall.cmd) --------------------------------------------------------------------------
function Remove-Copy {
    $dst = Get-CopyDir 2
    if (-not (Test-Path -LiteralPath $dst) -or -not (Test-Ours $dst 2)) { return }
    if (Get-Second) { Stop-With "Player 2's game is still open. Close it and run this again." }
    Remove-Name (Join-Path $dst "re8.exe") (Join-Path $script:Game "re8.exe")      # first: what is left can't be opened
    foreach ($f in [SplitFiles]::Walk($dst, $false)) {
        if ($f -eq $Marker -or $f -match '^reframework\\data\\') { continue }
        Remove-Name (Join-Path $dst $f) (Join-Path $script:Game $f)
    }
    $dirs = @(Get-ChildItem -LiteralPath $dst -Directory -Recurse | Sort-Object { $_.FullName.Length } -Descending)
    foreach ($d in $dirs) { if (-not @(Get-ChildItem -LiteralPath $d.FullName -Force).Count) { [IO.Directory]::Delete($d.FullName) } }
    Write-Host "Removed split screen's copy of the game for player 2. Its notes stay in: $dst"
    $where = $null; try { $where = Get-Remote } catch { }
    Write-Host "Player 2's saves stay too: win64_save_split2$(if ($where) { " in $where" } else { ", in Steam's folder with your saves" })."
}

# ---- the windows' places ---------------------------------------------------------------------------------------------
function Get-Monitors($on) {      # each one's x, y, width, height as it is now, the one with this name first
    foreach ($s in ([SplitWin]::Monitors() | Sort-Object { $_.name -ne $on }, { -not $_.primary }, name)) { , @($s.x, $s.y, $s.w, $s.h) }
}
function Get-Rects($layout, $b) {      # $b: the monitors' bounds, each x, y, width, height -> player 1's and player 2's
    $x, $y, $w, $h = $b[0]
    if ($layout -eq "monitors" -and $b.Count -gt 1) { return @($b[0], $b[1]) }
    if ($layout -eq "side") { $a = [Math]::Floor($w / 2); return @(@($x, $y, $a, $h), @(($x + $a), $y, ($w - $a), $h)) }
    $a = [Math]::Floor($h / 2)
    return @(@($x, $y, $w, $a), @($x, ($y + $a), $w, ($h - $a)))
}

Add-Type -AssemblyName System.Windows.Forms, System.Drawing

# ---- the two games ---------------------------------------------------------------------------------------------------
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class SplitWin
{
    [StructLayout(LayoutKind.Sequential)] public struct R { public int l, t, r, b; }
    delegate bool Each(IntPtr h, IntPtr p);
    [DllImport("user32.dll")] static extern bool EnumWindows(Each f, IntPtr p);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] static extern bool IsIconic(IntPtr h);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out R r);
    [DllImport("user32.dll", EntryPoint = "GetWindowLongPtrW")] static extern IntPtr GetLong(IntPtr h, int i);
    [DllImport("user32.dll", EntryPoint = "SetWindowLongPtrW")] static extern IntPtr SetLong(IntPtr h, int i, IntPtr v);
    [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int w, int hh, uint f);
    [DllImport("user32.dll")] static extern bool PostMessageW(IntPtr h, uint m, IntPtr w, IntPtr l);
    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] static extern bool BringWindowToTop(IntPtr h);
    [DllImport("user32.dll")] static extern bool AttachThreadInput(uint a, uint b, bool on);
    [DllImport("kernel32.dll")] static extern uint GetCurrentThreadId();
    [DllImport("user32.dll")] static extern bool SetProcessDpiAwarenessContext(IntPtr c);
    [DllImport("user32.dll")] static extern IntPtr SetThreadDpiAwarenessContext(IntPtr c);
    const long Frame = 0xC00000 | 0x40000 | 0x80000 | 0x20000 | 0x10000, NoActivate = 0x08000000, TopMost = 8;
    // the monitors' real pixels, whatever Windows' scaling (Windows 10 1703 and later; without it the scaled ones)
    public static void RealPixels()
    {
        try { if (!SetProcessDpiAwarenessContext(new IntPtr(-4))) SetThreadDpiAwarenessContext(new IntPtr(-4)); } catch (EntryPointNotFoundException) { }
    }
    // the monitors, asked of Windows each time: a game in full screen can give its own another size
    public class Mon { public string name; public bool primary; public int x, y, w, h; }
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)] struct MonInfo { public int size; public R all, work; public uint flags; [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string name; }
    delegate bool EachMon(IntPtr m, IntPtr dc, IntPtr r, IntPtr p);
    [DllImport("user32.dll")] static extern bool EnumDisplayMonitors(IntPtr dc, IntPtr clip, EachMon f, IntPtr p);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern bool GetMonitorInfoW(IntPtr m, ref MonInfo i);
    [DllImport("user32.dll")] static extern IntPtr MonitorFromWindow(IntPtr h, uint f);
    static Mon Info(IntPtr m)
    {
        var i = new MonInfo(); i.size = Marshal.SizeOf(typeof(MonInfo));
        if (!GetMonitorInfoW(m, ref i)) return null;
        return new Mon { name = i.name, primary = (i.flags & 1) != 0, x = i.all.l, y = i.all.t, w = i.all.r - i.all.l, h = i.all.b - i.all.t };
    }
    public static Mon[] Monitors()
    {
        var l = new System.Collections.Generic.List<Mon>();
        EnumDisplayMonitors(IntPtr.Zero, IntPtr.Zero, delegate(IntPtr m, IntPtr dc, IntPtr r, IntPtr p) { var i = Info(m); if (i != null) l.Add(i); return true; }, IntPtr.Zero);
        return l.ToArray();
    }
    public static string MonitorOf(IntPtr h) { var i = Info(MonitorFromWindow(h, 2)); return i == null ? "" : i.name; }
    // a process's largest visible window
    public static IntPtr Biggest(int pid)
    {
        IntPtr best = IntPtr.Zero; long most = 0;
        EnumWindows(delegate(IntPtr h, IntPtr p)
        {
            uint id; R r; GetWindowThreadProcessId(h, out id);
            if (id == (uint)pid && IsWindowVisible(h) && GetWindowRect(h, out r))
            {
                long a = (long)(r.r - r.l) * (r.b - r.t);
                if (a > most) { most = a; best = h; }
            }
            return true;
        }, IntPtr.Zero);
        return best;
    }
    public static bool HasFrame(IntPtr h) { return (GetLong(h, -16).ToInt64() & 0xC40000) != 0; }
    public static bool CantActivate(IntPtr h) { return (GetLong(h, -20).ToInt64() & NoActivate) != 0; }
    public static bool OnTop(IntPtr h) { return (GetLong(h, -20).ToInt64() & TopMost) != 0; }
    public static bool Small(IntPtr h) { return IsIconic(h); }
    public static int[] Rect(IntPtr h) { R r; GetWindowRect(h, out r); return new int[] { r.l, r.t, r.r - r.l, r.b - r.t }; }
    // no frame, its place, and for a controller player: a click in it doesn't take the keyboard. Only what differs is set. -> anything done
    public static bool Place(IntPtr h, int x, int y, int w, int hh, bool noActivate)
    {
        if (h == IntPtr.Zero || IsIconic(h)) return false;
        long st = GetLong(h, -16).ToInt64(), ex = GetLong(h, -20).ToInt64(), wantEx = noActivate ? ex | NoActivate : ex & ~NoActivate;
        int[] r = Rect(h);
        bool frame = (st & Frame) != 0;
        if (!frame && wantEx == ex && r[0] == x && r[1] == y && r[2] == w && r[3] == hh) return false;
        if (frame) SetLong(h, -16, new IntPtr(st & ~Frame));
        if (wantEx != ex) SetLong(h, -20, new IntPtr(wantEx));
        SetWindowPos(h, IntPtr.Zero, x, y, w, hh, 0x4000 | 0x10 | 0x4 | 0x200 | 0x20);
        return true;
    }
    // player 1's window let go of: it can take the keyboard, and isn't over everything
    public static void Free(IntPtr h)
    {
        if (h == IntPtr.Zero) return;
        long ex = GetLong(h, -20).ToInt64();
        if ((ex & NoActivate) != 0) SetLong(h, -20, new IntPtr(ex & ~NoActivate));
        Top(h, false);
    }
    // over the taskbar and everything, or back behind the program now in front
    public static void Top(IntPtr h, bool on)
    {
        if (OnTop(h) == on) return;
        const uint f = 0x4000 | 0x1 | 0x2 | 0x10 | 0x200;
        SetWindowPos(h, new IntPtr(on ? -1 : -2), 0, 0, 0, 0, f);
        IntPtr fg = GetForegroundWindow();
        if (!on && fg != IntPtr.Zero && fg != h) SetWindowPos(h, fg, 0, 0, 0, 0, f);
    }
    // a over b, both where and as large as they are
    [DllImport("user32.dll")] static extern IntPtr GetWindow(IntPtr h, uint next);
    public static void Over(IntPtr a, IntPtr b)
    {
        IntPtr h = GetWindow(a, 2);
        for (int n = 0; h != IntPtr.Zero && h != b && n < 1000; n++) h = GetWindow(h, 2);
        if (h != b) SetWindowPos(b, a, 0, 0, 0, 0, 0x4000 | 0x1 | 0x2 | 0x10 | 0x200);
    }
    [StructLayout(LayoutKind.Sequential)] struct Mem { public uint len, load; public ulong a, b, c, commitFree, e, f, g; }
    [DllImport("kernel32.dll")] static extern bool GlobalMemoryStatusEx(ref Mem m);
    public static double FreeGB() { var m = new Mem(); m.len = 64; return GlobalMemoryStatusEx(ref m) ? m.commitFree / 1073741824.0 : 999; }      // memory and page file
    public static void Close(IntPtr h) { PostMessageW(h, 0x10, IntPtr.Zero, IntPtr.Zero); }
    public static int FrontPid() { uint p; GetWindowThreadProcessId(GetForegroundWindow(), out p); return (int)p; }
    // Windows lets only the program in front hand the front on: done as if from that program
    public static void Front(IntPtr h)
    {
        uint pid, fg = GetWindowThreadProcessId(GetForegroundWindow(), out pid), me = GetCurrentThreadId();
        bool a = fg != 0 && fg != me && AttachThreadInput(me, fg, true);
        BringWindowToTop(h); SetForegroundWindow(h);
        if (a) AttachThreadInput(me, fg, false);
    }
}
// The dark window over player 2's half while their game starts. It never takes the keyboard, also not when it's clicked
public class SplitCover : System.Windows.Forms.Form
{
    public System.Windows.Forms.Label Say = new System.Windows.Forms.Label();
    public SplitCover()
    {
        FormBorderStyle = System.Windows.Forms.FormBorderStyle.None; StartPosition = System.Windows.Forms.FormStartPosition.Manual; ShowInTaskbar = false;
        BackColor = System.Drawing.Color.Black; Text = "Village split screen"; AutoScaleMode = System.Windows.Forms.AutoScaleMode.None;
        Say.Dock = System.Windows.Forms.DockStyle.Fill; Say.TextAlign = System.Drawing.ContentAlignment.MiddleCenter; Say.ForeColor = System.Drawing.Color.FromArgb(210, 210, 210);
        Controls.Add(Say);
    }
    protected override bool ShowWithoutActivation { get { return true; } }
    protected override System.Windows.Forms.CreateParams CreateParams { get { var p = base.CreateParams; p.ExStyle |= 0x08000000 | 0x80; return p; } }
    public void Put(int x, int y, int w, int h, string text)
    {
        if (Bounds != new System.Drawing.Rectangle(x, y, w, h)) { Bounds = new System.Drawing.Rectangle(x, y, w, h); Say.Font = new System.Drawing.Font("Segoe UI", Math.Max(10, h / 32), System.Drawing.GraphicsUnit.Pixel); }
        if (Say.Text != text) Say.Text = text;
        if (!Visible) Show();
    }
}
'@ -ReferencedAssemblies System.Windows.Forms, System.Drawing
function Get-Unix { return [DateTimeOffset]::UtcNow.ToUnixTimeSeconds() }
# REFramework writes its log as soon as the game opens: without that the mod isn't in it at all. Its first start may take minutes
# (its log goes on then, with one pause of 25 s on a fast PC, measured); once the mod's scripts run, coop8_split.lua answers within seconds
$script:Times = @{ wait = 60; quiet = 180; ready = 900; close = 10; gone = 10 }
if ($TestFacts) { foreach ($kv in $TestFacts.Split(';')) { $k, $v = $kv.Split('='); if ($script:Times.ContainsKey($k)) { $script:Times[$k] = [int]$v } } }
$script:Two = @{ proc = $null; since = 0; ready = $false }      # player 2's game
$script:OursAt = 0        # (when one of the two games was last in front)
$script:Shown = 0         # (0 split, 1 player 1's game whole: what it was before player 2's was)
$script:LookedAt = 0      # (for its crash tool)
$script:Want = @{ want = ""; id = ""; half = "0"; show = 0; inputs = @("keyboard", "pad"); layout = "stacked"; fps = 60; light = 0 }
$script:Phase = "idle"      # idle, copying, starting, running, closed (by itself), failed
$script:Msg = ""; $script:Id = "0"; $script:Told = ""; $script:ToldAt = 0; $script:SaidAt = 0; $script:CloseAt = $null; $script:FrontDone = $false; $script:Cover = $null
function Test-Two { return ($null -ne $script:Two.proc -and -not $script:Two.proc.HasExited) }
function Get-NotePath($name) { return (Join-Path $script:Game "reframework\data\coop8_split_$name.txt") }
function Read-Note($path) {      # "key=value" lines, whole ("end=1"), or nothing: read while it's being written, the next look has it
    $o = @{}
    try {
        $f = New-Object IO.FileStream $path, "Open", "Read", "ReadWrite, Delete"
        try { $text = (New-Object IO.StreamReader $f).ReadToEnd() } finally { $f.Dispose() }
        foreach ($l in ($text -split "`n")) { $k, $v = $l.Trim() -split '=', 2; if ($k) { $o[$k] = $v } }
    } catch [IO.IOException] { }
    if ($o["end"] -ne "1") { return @{} }
    return $o
}
$script:Born = [DateTime]::UtcNow
function Read-Want {
    # (one from an earlier evening doesn't count: player 1's game writes it anew just before it starts the helper)
    $f = New-Object IO.FileInfo (Get-NotePath "want")
    if (-not $f.Exists -or ($script:Born - $f.LastWriteTimeUtc).TotalSeconds -gt 20) { return }
    $o = Read-Note $f.FullName
    if ($o["v"] -ne "1" -or "look", "two", "one" -cnotcontains $o["want"] -or $o["id"] -notmatch '^\d{1,15}$') { return }
    $in = @("$($o["inputs"])".Split(',') | Where-Object { "keyboard", "pad" -ccontains $_ })
    if ($in.Count -ne 2) { $in = @("keyboard", "pad") }
    $fps = 60; if ($o["fps"] -match '^\d{1,3}$') { $fps = [int]$o["fps"] }
    $lay = if ("stacked", "side", "monitors" -ccontains $o["layout"]) { $o["layout"] } else { "stacked" }
    $show = if ("1", "2" -ccontains $o["show"]) { [int]$o["show"] } else { 0 }
    $script:Want = @{ want = $o["want"]; id = $o["id"]; half = $o["half"]; show = $show; inputs = $in; layout = $lay; fps = $fps; light = [int]($o["light"] -eq "1") }
}
function Say-State {      # what the lobby shows: written when it changed, and every second
    $t = "v=1`nid=$($script:Id)`nphase=$($script:Phase)`nmsg=$($script:Msg)`nmonitors=$([Windows.Forms.Screen]::AllScreens.Count)`ngame=$GamePid`n"
    $now = Get-Unix
    if ($t -eq $script:Told -and $now -eq $script:ToldAt) { return }
    $room = [SplitWin]::FreeGB().ToString("0", [Globalization.CultureInfo]::InvariantCulture)
    try { [IO.File]::WriteAllText((Get-NotePath "helper"), "${t}room=$room`ntime=$now`nend=1`n", $Utf8); $script:Told = $t; $script:ToldAt = $now } catch [IO.IOException] { }
}
function Set-Phase($phase, $msg) { $script:Phase = $phase; $script:Msg = $msg; Say-State }
function Write-Settings {      # what coop8_split.lua in player 2's copy reads
    $o = $script:Want
    $t = "v=1`nplayer=2`nplayers=2`ninputs=$($o.inputs -join ',')`nfps=$($o.fps)`nlight=$($o.light)`nsound=p1`ntime=$(Get-Unix)`nend=1`n"
    try { [IO.File]::WriteAllText((Join-Path (Get-CopyDir 2) "reframework\data\coop8_split.txt"), $t, $Utf8) } catch [IO.IOException] { }      # (being read just then: the next one, 5 s later)
}
# Is there no hope left that the mod starts in player 2's game? (Without it that is an ordinary game, on the normal saves: never left open long)
function Test-Hopeless($now) {
    $p = $script:Two; $f = New-Object IO.FileInfo (Join-Path (Get-CopyDir 2) "re2_framework_log.txt")
    if ($f.Exists -and [DateTimeOffset]::new($f.LastWriteTimeUtc).ToUnixTimeSeconds() -ge $p.since) {
        try {
            $r = New-Object IO.FileStream $f.FullName, "Open", "Read", "ReadWrite, Delete"
            try {
                if ($r.Length -ne $p.logSize) {
                    $p.logSize = $r.Length; $p.logAt = $now
                    if (-not $p.scriptsAt -and (New-Object IO.StreamReader $r).ReadToEnd().Contains("[coop8_")) { $p.scriptsAt = $now }
                }
            } finally { $r.Dispose() }
        } catch [IO.IOException] { }
    }
    if (-not $p.logAt) { return ($now - $p.since -ge $script:Times.wait) }
    if ($p.scriptsAt) { return ($now - $p.scriptsAt -ge $script:Times.wait) }
    return ($now - $p.logAt -ge $script:Times.quiet -or $now - $p.since -ge $script:Times.ready)
}
# Has player 2's game crashed? The game's own crash tool is open then, started by it, and the stopped game stays until that is closed
function Test-Crashed($now) {
    if ($now - $script:LookedAt -lt 2) { return $false }
    $script:LookedAt = $now; $exe = Join-Path (Get-CopyDir 2) "CrashReport.exe"
    foreach ($p in [Diagnostics.Process]::GetProcessesByName("CrashReport")) {
        try { if ($p.MainModule.FileName -ieq $exe -and $p.StartTime -gt $script:Two.proc.StartTime) { return $true } } catch { } finally { $p.Dispose() }
    }
    return $false
}
function Start-Two {
    $dir = Get-CopyDir 2
    Write-Settings
    Remove-Item -LiteralPath (Join-Path $dir "reframework\data\coop8_split_status.txt") -Force -ErrorAction SilentlyContinue
    $i = New-Object Diagnostics.ProcessStartInfo (Join-Path $dir "re8.exe")
    $i.WorkingDirectory = $dir; $i.UseShellExecute = $false
    $i.EnvironmentVariables["SteamAppId"] = $AppId; $i.EnvironmentVariables["SteamGameId"] = $AppId
    $script:Two = @{ proc = [Diagnostics.Process]::Start($i); since = (Get-Unix); ready = $false; logSize = 0; logAt = 0; scriptsAt = 0 }
    $script:FrontDone = $false
}
function Close-Two {      # asked to close; after a while ended. -> is it gone
    if (-not (Test-Two)) { $script:Two.proc = $null; $script:CloseAt = $null; return $true }
    $now = Get-Unix
    if ($null -eq $script:CloseAt) {
        $script:CloseAt = $now
        $h = [SplitWin]::Biggest($script:Two.proc.Id)
        if ($h -ne [IntPtr]::Zero) { [SplitWin]::Close($h) } else { try { $script:Two.proc.Kill() } catch { } }
    } elseif ($now - $script:CloseAt -ge $script:Times.close) { try { $script:Two.proc.Kill() } catch { } }
    return $false
}
# player 1's and player 2's half, on the monitor player 1's game was on when player 2 was added, and all of that monitor. Worked out again when a
# monitor changes: a game in full screen at another size than the desktop's gives it that size until it's in a window
function Update-Places($h1) {
    if ($null -eq $script:Places) { $script:On = [SplitWin]::MonitorOf($h1) }
    $t = if ($Bounds.StartsWith("@")) { [IO.File]::ReadAllText($Bounds.Substring(1)) } else { $Bounds }
    $b = @(if ($t) { @(foreach ($m in $t.Split(';')) { , @($m.Split(',') | ForEach-Object { [int]$_ }) }) } else { @(Get-Monitors $script:On | ForEach-Object { , $_ }) })
    $for = "$($script:Want.layout) $(@($b | ForEach-Object { $_ -join ',' }) -join ';')"
    if (-not $b.Count -or ($null -ne $script:Places -and $script:PlacesFor -eq $for)) { return }      # (no monitor for a moment: as it was)
    $script:Places = @(Get-Rects $script:Want.layout $b) + , $b[0]; $script:PlacesFor = $for
}
function Set-Cover($show) {
    if (-not $show) { if ($script:Cover) { $script:Cover.Dispose(); $script:Cover = $null }; return }
    if (-not $script:Cover) { $script:Cover = New-Object SplitCover }
    $r = $script:Places[1]
    $script:Cover.Put($r[0], $r[1], $r[2], $r[3], "Player 2's game is starting`n`n$($script:Msg)")
}
# Player 1's window: in its half while that game says it's a window by now ("half": never while it still has the whole screen), else left alone
function Step-Windows {
    $h1 = [SplitWin]::Biggest($GamePid); $h2 = if (Test-Two) { [SplitWin]::Biggest($script:Two.proc.Id) } else { [IntPtr]::Zero }
    $w = $script:Want; $on = $w.want -eq "two" -and "copying", "starting", "running" -contains $script:Phase
    if (-not $on) { $script:Places = $null; Set-Cover $false }
    elseif ($h1 -ne [IntPtr]::Zero) { Update-Places $h1 }
    $front = [SplitWin]::FrontPid(); $ours = $front -eq $GamePid -or ((Test-Two) -and $front -eq $script:Two.proc.Id)
    if ($ours) { $script:OursAt = Get-Unix }
    $shared = $w.inputs -contains "keyboard"      # (a controller player's window can't take the keyboard from the other)
    # split only while both play: else one of the games has the whole monitor (show, player 1's game decides) and the other stays under it, as large as it was
    if ($on -and $w.half -eq "1" -and $script:Places) {
        [int[]]$r = if ($w.show -eq 1 -or ($w.show -eq 2 -and $script:Shown -eq 1)) { $script:Places[2] } else { $script:Places[0] }; $script:HadOne = $true
        [SplitWin]::Place($h1, $r[0], $r[1], $r[2], $r[3], ($shared -and $w.inputs[0] -eq "pad")) | Out-Null
        if (-not $Bounds) { [SplitWin]::Top($h1, $ours) }      # (over the taskbar, unless another program is in front)
    } elseif ($script:HadOne) {
        $script:HadOne = $false; [SplitWin]::Free($h1)
        # (one of the two was in front: player 1's is now. Full screen comes back only in the game that is in front)
        if (-not $Bounds -and (Get-Unix) - $script:OursAt -le 3) { [SplitWin]::Front($h1) }
    }
    if ($on -and $script:Places) {
        [int[]]$r = $script:Places[$(if ($w.show -eq 2) { 2 } else { 1 })]
        # (not before the mod's scripts run in it: resized while the game still sets its picture up, it crashes, every time)
        if ($h2 -ne [IntPtr]::Zero -and ($script:Two.ready -or $script:Two.scriptsAt)) {
            [SplitWin]::Place($h2, $r[0], $r[1], $r[2], $r[3], ($shared -and $w.inputs[1] -eq "pad")) | Out-Null
            if (-not $Bounds) { [SplitWin]::Top($h2, $ours) }
        }
        if ($w.half -eq "1" -and $h2 -ne [IntPtr]::Zero) { if ($w.show -eq 1) { [SplitWin]::Over($h1, $h2) } elseif ($w.show -eq 2) { [SplitWin]::Over($h2, $h1) } }
        if ($w.show -ne 2) { $script:Shown = $w.show }
        Set-Cover ($script:Phase -ne "running" -and $w.show -eq 0)
        if ($script:Cover -and -not $Bounds) { [SplitWin]::Top($script:Cover.Handle, $ours) }
        if (-not $Bounds -and $ours) {
            # the keyboard stays with its player while the other game opens; both on controllers: with player 1
            $k = if ($w.inputs[1] -eq "keyboard") { 2 } else { 1 }
            if ($k -eq 1 -and $front -ne $GamePid -and (-not $script:FrontDone -or $shared)) { [SplitWin]::Front($h1) }
            if ($k -eq 2 -and $script:Phase -eq "running" -and -not $script:FrontDone) { [SplitWin]::Front($h2) }
        }
        if ($script:Phase -eq "running") { $script:FrontDone = $true }
    }
}
class SplitChanged : Exception { SplitChanged() : base("") {} }
$script:Pump = $null
function Step-Copying {      # called again and again while the copy is made: the notes, the dark window, and is it still wanted
    if (((Get-Date) - $script:PumpAt).TotalMilliseconds -lt 150) { return }
    $script:PumpAt = Get-Date
    Read-Want; Say-State
    if ($script:Want.want -ne "two" -or $script:Want.id -ne $script:Id -or -not (Test-One)) { throw [SplitChanged]::new() }
    Step-Windows; [Windows.Forms.Application]::DoEvents()
}
function Test-One { return -not $script:One.HasExited }
# What was just asked for (a new number): everything before player 2's game opens
function Start-Want {
    $script:Id = $script:Want.id; $w = $script:Want.want
    if ($w -ne "two") { Set-Phase $(if (Test-Two) { "closing" } else { "idle" }) ""; return }
    if ((Test-Two) -and $null -eq $script:CloseAt) { Set-Phase $(if ($script:Two.ready) { "running" } else { "starting" }) $script:Msg; $script:SaidAt = 0; return }
    if (Test-Two) { Set-Phase "copying" "Closing player 2's game first..."; return }      # (off and on again at once: Step-Game goes on when it's gone)
    try {
        $script:PumpAt = [DateTime]::MinValue
        Set-Phase "copying" $(if (Test-Path -LiteralPath (Join-Path (Get-CopyDir 2) "re8.exe")) { "Getting player 2's copy of the game ready..." } else { "Making player 2's copy of the game (only the first time)..." })
        Test-Ready $script:Want.inputs
        $script:Pump = { Step-Copying }; Step-Copying
        Update-Copy 2; Copy-Saves; Register-SteamFiles
        $script:PumpAt = [DateTime]::MinValue; Step-Copying
        Start-Two; Set-Phase "starting" "It's opening. This takes about 40 seconds."
    } catch {
        if ($_.Exception -is [SplitChanged]) { return }      # (the loop looks at what's asked for now)
        Set-Phase "failed" $(if ($_.Exception -is [SplitError]) { $_.Exception.Message } else { "Something went wrong: $($_.Exception.Message) ($($_.InvocationInfo.ScriptLineNumber))" })
    } finally { $script:Pump = $null }
}
function Step-Game {
    $now = Get-Unix; $w = $script:Want.want
    if ($null -ne $script:CloseAt -or ($w -ne "two" -and (Test-Two))) {
        if (Close-Two) { $script:Phase = "idle"; $script:Msg = ""; if ($w -eq "two") { Start-Want } }
        return
    }
    if ($script:Phase -eq "closing") { $script:Phase = "idle" }
    if ("starting", "running" -notcontains $script:Phase) { return }
    if (-not (Test-Two)) {
        $script:Two.proc = $null
        if ($script:Two.ready) { Set-Phase "closed" "Player 2's game has closed." } else { Set-Phase "failed" "Player 2's game closed while it was starting." }
        return
    }
    if (Test-Crashed $now) {      # (its crash tool is left to the player)
        try { $script:Two.proc.Kill(); $script:Two.proc.WaitForExit(5000) | Out-Null } catch { }
        $script:Two.proc = $null
        if ($script:Two.ready) { Set-Phase "closed" "Player 2's game crashed." } else { Set-Phase "failed" "Player 2's game crashed while it was starting." }
        return
    }
    if ($script:Phase -eq "starting") {
        $s = Read-Note (Join-Path (Get-CopyDir 2) "reframework\data\coop8_split_status.txt")
        if ($s["ready"] -eq "1" -and $s["player"] -eq "2" -and [int64]$s["time"] -ge $script:Two.since) { $script:Two.ready = $true; Set-Phase "running" "" }
        elseif (Test-Hopeless $now) {
            # (a copy without the mod would save as the normal game does: it is never left open)
            try { $script:Two.proc.Kill(); $script:Two.proc.WaitForExit(5000) | Out-Null } catch { }
            $script:Two.proc = $null
            Set-Phase "failed" "village-coop didn't start in player 2's game, so it was closed. Running Install.cmd again may help."
        } elseif ($now - $script:Two.since -ge $script:Times.wait) { $script:Msg = "It's getting ready. The first start takes a few minutes longer." }
    }
    if ($now - $script:SaidAt -ge 5) { $script:SaidAt = $now; Write-Settings }
}
function Invoke-Serve {
    try { $script:One = [Diagnostics.Process]::GetProcessById($GamePid) } catch { return }
    if ($script:One.MainModule.FileName -ine (Join-Path $script:Game "re8.exe")) { return }
    # one helper for a game. (Player 1's game closed and opened again at once: the old helper is let finish)
    $hash = [BitConverter]::ToString([Security.Cryptography.SHA1]::Create().ComputeHash([Text.Encoding]::UTF8.GetBytes($script:Game.ToLowerInvariant()))).Replace("-", "")
    $lock = New-Object Threading.Mutex $false, "Local\village-coop-split-$hash"
    $mine = { param($ms) try { $lock.WaitOne($ms) } catch [Threading.AbandonedMutexException] { $true } }
    if (-not (& $mine 0)) {
        if ((Read-Note (Get-NotePath "helper"))["game"] -eq "$GamePid" -or -not (& $mine 40000)) { return }
    }
    try {
        if (-not $Bounds) { [SplitWin]::RealPixels() }
        $p = Get-Second
        if ($p) { $script:Two = @{ proc = $p; since = 0; ready = $true; logSize = 0; logAt = 0; scriptsAt = 0 }; $script:FrontDone = $true }
        $gone = $null
        while ($true) {
            try {
                if (-not (Test-One)) {
                    if ($null -eq $gone) { $gone = Get-Unix; Set-Cover $false; $script:Want.want = "" }
                    if ("copying", "starting" -contains $script:Phase) { $gone = 0 }      # (not playing yet: nothing to wait for)
                    if (-not (Test-Two) -or ((Get-Unix) - $gone -ge $script:Times.gone -and (Close-Two))) { return }
                } else {
                    Read-Want
                    if ($script:Want.id -and $script:Want.id -ne $script:Id) { Start-Want }
                    Step-Game; Step-Windows; Say-State
                }
            } catch {
                $m = "Something went wrong: $($_.Exception.Message) ($($_.InvocationInfo.ScriptLineNumber))"
                if ($m -ne $script:LastError) { $script:LastError = $m; Write-Host $m }
            }
            [Windows.Forms.Application]::DoEvents()
            Start-Sleep -Milliseconds 80
        }
    } finally { Set-Cover $false; $lock.ReleaseMutex() }
}

# ---- one step --------------------------------------------------------------------------------------------------------
$script:Game = if ($GameDir) { $GameDir.TrimEnd('\', '/') } else { Find-Game }
try {
    if ($Do -eq "name") { Write-Host ([bool](Test-SteamName $Name)); exit 0 }
    if ($Do -eq "user") { Write-Host (Get-UserNumber $Name); exit 0 }
    if ($Do -eq "rects") {
        $b = @(foreach ($m in $Bounds.Split(';')) { , @($m.Split(',') | ForEach-Object { [int]$_ }) })
        Write-Host ((Get-Rects $Layout $b | ForEach-Object { $_ -join ',' }) -join ' '); exit 0
    }
    if ("serve", "prepare", "saves", "check", "remove", "steam" -cnotcontains $Do) {
        Write-Host "This is village-coop's helper for split screen. The game starts it: add a player on this PC in the Co-op lobby."; exit 0
    }
    if (-not $script:Game -or -not (Test-Path -LiteralPath (Join-Path $script:Game "re8.exe"))) { Stop-With "Resident Evil Village (Steam) was not found. Is it installed through Steam?" }
    switch ($Do) {
        "serve" { Invoke-Serve }
        "prepare" { Update-Copy 2 }
        "saves" { Copy-Saves; Register-SteamFiles }
        "check" { Test-Ready $Inputs.Split(',') }
        "remove" { Remove-Copy }
        "steam" { Invoke-SteamFiles }
    }
    exit 0
} catch {
    if ($_.Exception -is [SplitError]) { Write-Host $_.Exception.Message } else { Write-Host "Something went wrong: $($_.Exception.Message) ($($_.InvocationInfo.ScriptLineNumber))" }
    exit 1
}
