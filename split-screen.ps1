# split-screen.ps1: village-coop's split screen. Two players on one PC, each with half the screen, their own controls and
# their own saves. Double-click "Split screen.cmd" in the unzipped folder: it opens this script's window.
#
# What it does when you press Start:
#   1. Makes (the first time) or updates one private copy of the game per player, beside the game: "... - split screen
#      player 1" and "... player 2". The game's big files are hard links, so they take no extra space; the settings and
#      the reframework folder are real copies, about 250 MB each. A copy has a marker file, village-coop-split-copy.txt:
#      a folder without it is never touched.
#   2. The first time, copies your normal saves to split screen's own save folder (win64_save_split1; player 2 gets only
#      the settings and unlocks) and tells Steam about the copied files, or the game wouldn't list them.
#   3. Starts both games and puts each in its half.
# Your normal saves (win64_save) and your game folder are only read, never written.
#
# The copy rules, the windows' places and handing copied saves to Steam are done as in kingkiller1195's re7mp
# (github.com/kingkiller1195/re7mp, MIT; see THIRD-PARTY.txt).
#
# Options: -GameDir <folder with re8.exe>. For the installer and the tests: -NoWindow -Do <prepare|saves|check|remove|steam|
# rects|name|play|choices|room>, -Again, -Inputs, -Layout, -Bounds, -Name, -TestRemote <folder> (in place of Steam's folder with the saves:
# Steam is then never told anything), -TestFacts <what is running, in place of looking>.

param(
    [string]$GameDir = "",
    [switch]$NoWindow,
    [string]$Do = "",
    [switch]$Again,
    [string]$Inputs = "keyboard,pad",
    [string]$Layout = "stacked",
    [string]$Bounds = "",
    [string]$Name = "",
    [string]$TestRemote = "",
    [string]$TestFacts = "",
    [string]$TestSteamPath = "",
    [string]$Steps = "",
    [int]$Fps = 60,
    [switch]$Light,
    [string]$TestChoices = "",
    [string]$TestPicture = ""
)
$ErrorActionPreference = "Stop"
$GameFolderName = "Resident Evil Village BIOHAZARD VILLAGE"
$AppId = "1196590"
$Marker = "village-coop-split-copy.txt"
$Manifest = "village-coop-split-files.txt"
$SteamList = "village-coop-split-steam.txt"        # copied saves Steam hasn't been told about yet
$CopyMark = "village-coop-split-copying.txt"      # there while saves are being copied: found at a start, the copying broke off
$OwnerFile = "village-coop-split-account.txt"     # whose saves (Steam account number) the mod's notes in this copy belong to
$BackupDir = "split-screen save backups"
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
# What is running and possible now: steam, user (the signed-in account's number), re8 (how many), links
function Get-Facts {
    $f = @{ steam = 0; user = 0; re8 = 0; links = 1 }
    if ($TestFacts) { foreach ($kv in $TestFacts.Split(';')) { $k, $v = $kv.Split('='); $f[$k] = [int64]$v }; return $f }
    $ap = Get-ItemProperty "HKCU:\Software\Valve\Steam\ActiveProcess" -ErrorAction SilentlyContinue
    if ($ap -and $ap.pid -and (Get-Process -Id $ap.pid -ErrorAction SilentlyContinue)) { $f.steam = 1; $f.user = Get-UserNumber $ap.ActiveUser }
    $f.re8 = @(Get-Process re8 -ErrorAction SilentlyContinue).Count
    $root = [IO.Path]::GetPathRoot($script:Game)
    if ($root -match '^[A-Za-z]:') { $f.links = [int]((New-Object IO.DriveInfo $root).DriveFormat -eq "NTFS") } else { $f.links = 0 }
    return $f
}
function Get-Remote {      # Steam's folder with this game's saves, for the account signed in
    if ($TestRemote) { return $TestRemote }
    $steam = Get-SteamPath; $f = Get-Facts
    if (-not $steam -or -not $f.steam -or -not $f.user) { Stop-With "Start Steam and sign in, then press Start." }
    return (Join-Path $steam "userdata\$($f.user)\$AppId\remote")
}
function Test-Ours($dir, $n) {
    $m = Join-Path $dir $Marker
    return (Test-Path -LiteralPath $m) -and ([IO.File]::ReadAllText($m).Trim() -eq "player=$n")
}

# ---- may it start? ---------------------------------------------------------------------------------------------------
function Test-Ready($inputs) {      # stops with a sentence when split screen can't start now
    $f = Get-Facts
    if (-not (Test-Path -LiteralPath (Join-Path $script:Game "reframework\autorun\coop8_split.lua")) -or -not (Test-Path -LiteralPath (Join-Path $script:Game "dinput8.dll"))) {
        Stop-With "Install village-coop first: run Install.cmd in this folder, then press Start."
    }
    if (-not $f.steam) { Stop-With "Start Steam and sign in, then press Start." }
    if (-not $f.user) { Stop-With "Steam is running, but nobody is signed in. Please sign in, then press Start." }
    if ($f.re8 -gt 0) { Stop-With "Resident Evil Village is already running. Close it, then press Start." }
    if (-not $f.links) { Stop-With "The game is on a drive that can't share files between copies (it needs NTFS). Move the game to another drive in Steam, then press Start." }
    if (@($inputs | Where-Object { $_ -eq "keyboard" }).Count -gt 1) { Stop-With "Only one player can use the keyboard and mouse. Pick a controller for the other." }
}

# ---- the copies ------------------------------------------------------------------------------------------------------
# Never taken over: what a running game leaves behind, and other installs' leftovers
$SkipFiles = '^(re2_framework_log.*|reframework_crash.*|reframework_accessed_files\.txt|reframework_loose_files\.txt|.*\.dmp|.*\.mdmp|dinput8\.dll\.backup\d*|steam_appid\.txt|village-coop-split-.*)$'
# The copy's own from its first start on: settings outside reframework\, which the game, REFramework or another mod may write (a link
# would write into the real game folder)
$OwnFiles = '\.(ini|txt|cache|json|cfg|log|toml|xml)$'
# The mod's notes that belong to player 1's saves: they are copied when the saves are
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
            Stop-With "There is already a folder named `"$(Split-Path -Leaf $dst)`" that isn't village-coop's (player $n's copy goes there). Rename or move it, then press Start."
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
        if (($top -and $leaf -match $SkipFiles) -or $f -match '^_storage_\\') { continue }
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
function Test-SteamName($s) { return $s -cmatch '\Awin64_save_split[12]/data\d{2,3}(-1|Slot)?\.bin\z' }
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
function Copy-Saves([switch]$Again) {
    if ((Get-Facts).re8 -gt 0) { Stop-With "Resident Evil Village is running. Close it first." }
    $remote = Get-Remote; $normal = Join-Path $remote "win64_save"
    $mine = @(if (Test-Path -LiteralPath $normal) { Get-ChildItem -LiteralPath $normal -Filter "data*.bin" -File })
    if (-not $mine.Count) { Stop-With "No normal saves found. Start Resident Evil Village once by itself (as far as its main menu), close it, then press Start." }
    $copy1 = Get-CopyDir 1; $todo = New-Object Collections.Generic.List[string]
    $d1 = Join-Path $remote "win64_save_split1"; $d2 = Join-Path $remote "win64_save_split2"
    $has = { param($d) (Test-Path -LiteralPath $d) -and @(Get-ChildItem -LiteralPath $d -Filter "data*.bin" -File).Count -gt 0 }
    $old1 = & $has $d1; $mark = Join-Path $copy1 $CopyMark
    $broke = (Test-Path -LiteralPath $mark) -and [IO.File]::ReadAllText($mark).Trim() -eq [string](Get-Facts).user
    Switch-Notes 1; Switch-Notes 2
    if ($Again -or $broke -or -not $old1) {
        $data = Join-Path $copy1 "reframework\data"; $from = Join-Path $script:Game "reframework\data"
        $gone = @(if ($old1) { Get-ChildItem -LiteralPath $d1 -Filter "data*.bin" -File | Where-Object { (Test-SteamName "win64_save_split1/$($_.Name)") -and $mine.Name -notcontains $_.Name } })
        if ($old1 -and -not $broke) {      # the ones it replaces are kept, the newest five times
            $root = Join-Path $copy1 $BackupDir; $bak = Join-Path $root ([DateTime]::Now.ToString("yyyy-MM-dd HH-mm-ss"))
            [IO.Directory]::CreateDirectory((Join-Path $bak "win64_save_split1")) | Out-Null; [IO.Directory]::CreateDirectory((Join-Path $bak "notes")) | Out-Null
            foreach ($f in Get-ChildItem -LiteralPath $d1 -File) { [IO.File]::Copy($f.FullName, (Join-Path $bak "win64_save_split1\$($f.Name)"), $true) }
            foreach ($f in Get-Notes 1) { [IO.File]::Copy($f.FullName, (Join-Path $bak "notes\$($f.Name)"), $true) }
            $olds = @(Get-ChildItem -LiteralPath $root -Directory | Sort-Object Name)
            for ($i = 0; $i -lt $olds.Count - 5; $i++) { Remove-Item -LiteralPath $olds[$i].FullName -Recurse -Force }
        }
        # what Steam is to be told, and that copying has begun, are written first: broken off, the next start does all of it again
        $tell = @($gone | ForEach-Object { "-win64_save_split1/$($_.Name)" }) + @($mine | ForEach-Object { "+win64_save_split1/$($_.Name)" })
        [IO.File]::AppendAllText((Join-Path $copy1 $SteamList), (($tell -join "`n") + "`n"), $Utf8)
        [IO.File]::WriteAllText($mark, [string](Get-Facts).user, $Utf8)
        foreach ($f in $gone) { Set-Writable $f.FullName; [IO.File]::Delete($f.FullName) }
        foreach ($f in Get-Notes 1) { Set-Writable $f.FullName; [IO.File]::Delete($f.FullName) }
        foreach ($f in @(Get-ChildItem -LiteralPath $from -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -match $SaveNotes })) { Copy-Own $f.FullName (Join-Path $data $f.Name) }
        [IO.Directory]::CreateDirectory($d1) | Out-Null
        foreach ($f in $mine) { Copy-Own $f.FullName (Join-Path $d1 $f.Name) }
        [IO.File]::Delete($mark)
    }
    if (-not (& $has $d2)) {
        $sys = @($mine | Where-Object { $_.Name -eq "data00-1.bin" })
        if ($sys.Count) {
            [IO.Directory]::CreateDirectory($d2) | Out-Null
            Copy-Own $sys[0].FullName (Join-Path $d2 "data00-1.bin"); $todo.Add("+win64_save_split2/data00-1.bin")
        }
    }
    if ($todo.Count) { [IO.File]::AppendAllText((Join-Path $copy1 $SteamList), (($todo -join "`n") + "`n"), $Utf8) }
}
# The game lists what Steam knows, not what is on the disk: each copied save is given to Steam once, the same bytes. In a process of its
# own, so Steam shows the game as running only that long. Only names in the two split-screen folders ever go there.
function Register-SteamFiles {
    if ($TestRemote) { return }
    $list = Join-Path (Get-CopyDir 1) $SteamList
    if (-not (Test-Path -LiteralPath $list)) { return }
    $p = Start-Process powershell -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -NoWindow -Do steam -GameDir `"$script:Game`"" -WindowStyle Hidden -PassThru
    if (-not $p.WaitForExit(60000)) { $p.Kill(); Stop-With "Steam didn't answer about the copied saves. Restart Steam, then press Start." }
    if (Test-Path -LiteralPath $list) { Stop-With "Steam didn't take the copied saves. Restart Steam, then press Start." }
}
function Invoke-SteamFiles {      # (in that process)
    if ((Get-Facts).re8 -gt 0) { exit 1 }
    $list = Join-Path (Get-CopyDir 1) $SteamList; $remote = Get-Remote
    $env:SteamAppId = $AppId; $env:SteamGameId = $AppId
    $dll = (Join-Path (Get-CopyDir 1) "steam_api64.dll")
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
function Remove-Copies {
    foreach ($p in Get-Process re8 -ErrorAction SilentlyContinue) {
        if ($p.Path -and ((Get-CopyDir 1), (Get-CopyDir 2)) -contains (Split-Path -Parent $p.Path)) { Stop-With "Split screen's games are still open. Close them and run this again." }
    }
    $any = $false
    foreach ($n in 1, 2) {
        $dst = Get-CopyDir $n
        if (-not (Test-Path -LiteralPath $dst) -or -not (Test-Ours $dst $n)) { continue }
        $any = $true
        Remove-Name (Join-Path $dst "re8.exe") (Join-Path $script:Game "re8.exe")      # first: what is left can't be opened
        foreach ($f in [SplitFiles]::Walk($dst, $false)) {
            if ($f -eq $Marker -or $f -match '^reframework\\data\\' -or $f.StartsWith("$BackupDir\")) { continue }
            Remove-Name (Join-Path $dst $f) (Join-Path $script:Game $f)
        }
        $dirs = @(Get-ChildItem -LiteralPath $dst -Directory -Recurse | Sort-Object { $_.FullName.Length } -Descending)
        foreach ($d in $dirs) { if (-not @(Get-ChildItem -LiteralPath $d.FullName -Force).Count) { [IO.Directory]::Delete($d.FullName) } }
        Write-Host "Removed split screen's copy of the game for player $n. Its notes stay in: $dst"
    }
    if ($any) {
        $where = $null; try { $where = Get-Remote } catch { }
        Write-Host "The split-screen saves stay too: win64_save_split1 and win64_save_split2$(if ($where) { " in $where" } else { ", in Steam's folder with your saves" })."
    }
}

# ---- the windows' places ---------------------------------------------------------------------------------------------
function Get-Monitors {      # each one's x, y, width, height, the main one first
    Add-Type -AssemblyName System.Windows.Forms
    foreach ($s in ([Windows.Forms.Screen]::AllScreens | Sort-Object { -not $_.Primary }, DeviceName)) { , @($s.Bounds.X, $s.Bounds.Y, $s.Bounds.Width, $s.Bounds.Height) }
}
function Get-Rects($layout, $b) {      # $b: the monitors' bounds, each x, y, width, height -> player 1's and player 2's
    $x, $y, $w, $h = $b[0]
    if ($layout -eq "monitors") { return @($b[0], $b[1]) }
    if ($layout -eq "side") { $a = [Math]::Floor($w / 2); return @(@($x, $y, $a, $h), @(($x + $a), $y, ($w - $a), $h)) }
    $a = [Math]::Floor($h / 2)
    return @(@($x, $y, $w, $a), @($x, ($y + $a), $w, ($h - $a)))
}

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
    // over the taskbar and everything, or back behind the program now in front
    public static void Top(IntPtr h, bool on)
    {
        if (OnTop(h) == on) return;
        const uint f = 0x4000 | 0x1 | 0x2 | 0x10 | 0x200;
        SetWindowPos(h, new IntPtr(on ? -1 : -2), 0, 0, 0, 0, f);
        IntPtr fg = GetForegroundWindow();
        if (!on && fg != IntPtr.Zero && fg != h) SetWindowPos(h, fg, 0, 0, 0, 0, f);
    }
    [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h, int how);
    public static void ShowQuietly(IntPtr h, int x, int y) { ShowWindow(h, 4); SetWindowPos(h, IntPtr.Zero, x, y, 0, 0, 0x4000 | 0x1 | 0x4 | 0x10); }      // (without taking the keyboard)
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
'@
$script:Players = @{}      # n -> @{ proc; since; ready }
foreach ($n in 1, 2) { $script:Players[$n] = @{ proc = $null; since = 0; ready = $false } }
$script:Phase = "idle"     # idle, starting, running, stopping
$script:Msg = "Ready. Your normal saves and game folder stay as they are."
$script:Queue = @(); $script:Opts = $null; $script:SaidAt = 0; $script:StopAt = $null; $script:FrontDone = $false
# REFramework writes its log as soon as the game opens: without that the mod isn't in it at all. Its first start may take minutes
# (its log goes on then, with one pause of 25 s on a fast PC, measured); once the mod's scripts run, coop8_split.lua answers within seconds
$script:LogFor = 60; $script:QuietFor = 180; $script:ReadyFor = 900; $script:CloseFor = 10
if ($TestFacts -match '(^|;)wait=(\d+)') { $script:LogFor = [int]$Matches[2] }
if ($TestFacts -match '(^|;)quiet=(\d+)') { $script:QuietFor = [int]$Matches[2] }
if ($TestFacts -match '(^|;)ready=(\d+)') { $script:ReadyFor = [int]$Matches[2] }
if ($TestFacts -match '(^|;)close=(\d+)') { $script:CloseFor = [int]$Matches[2] }
function Get-Unix { return [DateTimeOffset]::UtcNow.ToUnixTimeSeconds() }
function Test-Alive($n) { $p = $script:Players[$n].proc; return ($null -ne $p -and -not $p.HasExited) }
function Write-Settings($n) {      # what coop8_split.lua in that copy reads
    $o = $script:Opts
    $t = "v=1`nplayer=$n`nplayers=2`ninputs=$($o.inputs -join ',')`nfps=$($o.fps)`nlight=$([int][bool]$o.light)`nsound=$($o.sound)`ntime=$(Get-Unix)`nend=1`n"
    $p = Join-Path (Get-CopyDir $n) "reframework\data\coop8_split.txt"
    try { [IO.File]::WriteAllText($p, $t, $Utf8) } catch [IO.IOException] { }      # (being read just then: the next one, 5 s later)
}
function Read-Status($n) {      # what that game says back, or nothing
    $p = Join-Path (Get-CopyDir $n) "reframework\data\coop8_split_status.txt"
    $o = @{}
    try { foreach ($l in ([IO.File]::ReadAllText($p) -split "`n")) { $k, $v = $l.Trim() -split '=', 2; if ($k) { $o[$k] = $v } } } catch [IO.IOException] { }
    if ($o["end"] -ne "1" -or $o["player"] -ne "$n") { return @{} }
    return $o
}
# Is there no hope left that the mod starts in this game? (Without it that is an ordinary game, on the normal saves: never left open long)
function Test-Hopeless($n, $now) {
    $p = $script:Players[$n]; $f = New-Object IO.FileInfo (Join-Path (Get-CopyDir $n) "re2_framework_log.txt")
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
    if (-not $p.logAt) { return ($now - $p.since -ge $script:LogFor) }
    if ($p.scriptsAt) { return ($now - $p.scriptsAt -ge $script:LogFor) }
    return ($now - $p.logAt -ge $script:QuietFor -or $now - $p.since -ge $script:ReadyFor)
}
function Find-Running {      # games of ours still open from before (the launcher was closed)
    foreach ($n in 1, 2) {
        $exe = Join-Path (Get-CopyDir $n) "re8.exe"
        $p = Get-Process re8 -ErrorAction SilentlyContinue | Where-Object { $_.Path -and $_.Path -ieq $exe } | Select-Object -First 1
        if ($p) { $script:Players[$n] = @{ proc = $p; since = 0; ready = $true }; $script:Phase = "running"; $script:Msg = "Both games are running." }
    }
    if ($script:Phase -eq "running") {
        foreach ($n in 1, 2) { if (-not (Test-Alive $n)) { $script:Msg = "Player $n's game has closed. Start opens it again." } }
    }
}
function Start-Player($n) {
    $dir = Get-CopyDir $n
    Write-Settings $n
    Remove-Item -LiteralPath (Join-Path $dir "reframework\data\coop8_split_status.txt") -Force -ErrorAction SilentlyContinue
    $i = New-Object Diagnostics.ProcessStartInfo (Join-Path $dir "re8.exe")
    $i.WorkingDirectory = $dir; $i.UseShellExecute = $false
    $i.EnvironmentVariables["SteamAppId"] = $AppId; $i.EnvironmentVariables["SteamGameId"] = $AppId
    $script:Players[$n] = @{ proc = [Diagnostics.Process]::Start($i); since = (Get-Unix); ready = $false; logSize = 0; logAt = 0; scriptsAt = 0 }
    $script:Msg = "Starting player $n's game..."
}
# Everything before the games open. $tell: called between the steps, with a sentence (the window shows it)
function Start-Games($opts, $tell) {
    $missing = @(foreach ($n in 1, 2) { if (-not (Test-Alive $n)) { $n } })
    if (-not $missing.Count) { return }
    if (@($opts.inputs | Where-Object { $_ -eq "keyboard" }).Count -gt 1) { Stop-With "Only one player can use the keyboard and mouse. Pick a controller for the other." }
    $script:Opts = $opts
    if ($missing.Count -eq 2) {
        Test-Ready $opts.inputs
        $first = -not (Test-Path -LiteralPath (Join-Path (Get-CopyDir 2) $Marker))
        foreach ($n in 1, 2) { & $tell $(if ($first) { "Making player $n's copy of the game (only the first time)..." } else { "Getting player $n's game ready..." }); Update-Copy $n }
        & $tell "Checking the saves..."
        Copy-Saves; Register-SteamFiles
    }
    $script:Queue = $missing; $script:Phase = "starting"; $script:StopAt = $null; $script:FrontDone = $false
}
function Stop-Games {
    $script:Queue = @()
    foreach ($n in 1, 2) { if (Test-Alive $n) { $h = [SplitWin]::Biggest($script:Players[$n].proc.Id); if ($h -ne [IntPtr]::Zero) { [SplitWin]::Close($h) } } }
    $script:StopAt = Get-Unix; $script:Phase = "stopping"; $script:Msg = "Closing both games..."
}
# Four times a second: who is there, whose turn it is to start, the windows in their places, the settings kept fresh
function Step-Games($rects, $mine) {
    $now = Get-Unix
    foreach ($n in 1, 2) {
        $p = $script:Players[$n]
        if ($null -ne $p.proc -and $p.proc.HasExited) {
            $p.proc = $null
            if ($script:Phase -ne "stopping") {
                $script:Msg = if ($p.ready) { "Player $n's game has closed. Start opens it again." } else { "Player $n's game closed while starting. Press Start to try again." }
                if (-not $p.ready) { $script:Queue = @() }
            }
        }
    }
    $alive = @(foreach ($n in 1, 2) { if (Test-Alive $n) { $n } })
    if ($script:Phase -eq "stopping") {
        if (-not $alive.Count) { $script:Phase = "idle"; $script:Msg = "Both games are closed." }
        elseif ($now - $script:StopAt -ge $script:CloseFor) { foreach ($n in $alive) { try { $script:Players[$n].proc.Kill() } catch { } } }
        return
    }
    $waiting = $null
    foreach ($n in $alive) {
        $p = $script:Players[$n]
        if ($p.ready) { continue }
        $waiting = $n
        $s = Read-Status $n
        if ($s["ready"] -eq "1" -and [int64]$s["time"] -ge $p.since) { $p.ready = $true; $waiting = $null }
        elseif (Test-Hopeless $n $now) {
            # (a copy without the mod would save as the normal game does: it is never left open)
            try { $p.proc.Kill(); $p.proc.WaitForExit(5000) | Out-Null } catch { }
            $p.proc = $null; $script:Queue = @(); $waiting = $null
            $script:Msg = "village-coop didn't start in player $n's game, so it was closed. Run Install.cmd again, then press Start."
            $alive = @($alive | Where-Object { $_ -ne $n })
        }
        elseif ($now - $p.since -ge $script:LogFor) { $script:Msg = "Player $n's game is getting ready. The first start takes a few minutes longer." }
    }
    if ($script:Phase -eq "starting" -and $null -eq $waiting) {
        if ($script:Queue.Count) { $n = $script:Queue[0]; $script:Queue = @($script:Queue | Select-Object -Skip 1); Start-Player $n; return }
        if ($alive.Count -eq 2) { $script:Msg = "Both games are running." }
        $script:Phase = "running"
    }
    if (-not $alive.Count) { if ($script:Phase -ne "starting") { $script:Phase = "idle" }; return }
    if ($null -eq $script:Opts) { return }
    if ($now - $script:SaidAt -ge 5) { $script:SaidAt = $now; foreach ($n in $alive) { Write-Settings $n } }
    $front = [SplitWin]::FrontPid(); $ours = @($alive | ForEach-Object { $script:Players[$_].proc.Id })
    foreach ($n in $alive) {
        $h = [SplitWin]::Biggest($script:Players[$n].proc.Id)
        if ($h -eq [IntPtr]::Zero) { continue }
        $r = $rects[$n - 1]
        [SplitWin]::Place($h, $r[0], $r[1], $r[2], $r[3], ($script:Opts.inputs[$n - 1] -eq "pad" -and $script:Opts.inputs -contains "keyboard")) | Out-Null
        if (-not $mine) { [SplitWin]::Top($h, ($ours -contains $front)) }      # (over the taskbar, unless another program is in front)
    }
    if ($script:Phase -eq "running" -and -not $script:FrontDone -and $alive.Count -eq 2) {
        $script:FrontDone = $true
        $k = [Math]::Max(0, [array]::IndexOf([string[]]$script:Opts.inputs, "keyboard")) + 1      # the keyboard's player, or player 1
        if (-not $mine) { [SplitWin]::Front([SplitWin]::Biggest($script:Players[$k].proc.Id)) }
    }
}
function Get-State {
    $ps = foreach ($n in 1, 2) {
        $a = Test-Alive $n; $h = if ($a) { [SplitWin]::Biggest($script:Players[$n].proc.Id) } else { [IntPtr]::Zero }; $w = $h -ne [IntPtr]::Zero
        [ordered]@{ alive = $a; pid = $(if ($a) { $script:Players[$n].proc.Id } else { 0 }); rect = $(if ($w) { [SplitWin]::Rect($h) -join ',' } else { "" })
            frame = $(if ($w) { [SplitWin]::HasFrame($h) } else { $false }); noactivate = $(if ($w) { [SplitWin]::CantActivate($h) } else { $false }) }
    }
    return [ordered]@{ phase = $script:Phase; msg = $script:Msg; players = @($ps) }
}
# ---- what was chosen -------------------------------------------------------------------------------------------------
$ChoicesFile = if ($TestChoices) { $TestChoices } else { Join-Path $env:LOCALAPPDATA "village-coop\split-screen.json" }
$FpsList = 30, 60, 90, 120      # (as coop8_split.lua takes them)
function Get-Choices {
    $c = [ordered]@{ p1 = "keyboard"; p2 = "pad"; layout = "stacked"; monitor = 1; fps = 60; light = $false; sound = "p1" }
    try { $o = [IO.File]::ReadAllText($ChoicesFile) | ConvertFrom-Json } catch { return $c }
    if ($o -isnot [Management.Automation.PSCustomObject]) { return $c }
    foreach ($k in "p1", "p2") { if ($o.$k -is [string] -and "keyboard", "pad" -ccontains $o.$k) { $c[$k] = $o.$k } }
    if ($c.p1 -eq "keyboard" -and $c.p2 -eq "keyboard") { $c.p2 = "pad" }
    if ($o.layout -is [string] -and "stacked", "side", "monitors" -ccontains $o.layout) { $c.layout = $o.layout }
    if ($o.monitor -is [int] -and $o.monitor -ge 1 -and $o.monitor -le 16) { $c.monitor = $o.monitor }
    if ($o.fps -is [int] -and $FpsList -contains $o.fps) { $c.fps = $o.fps }
    if ($o.light -is [bool]) { $c.light = $o.light }
    if ($o.sound -is [string] -and "p1", "both" -ccontains $o.sound) { $c.sound = $o.sound }
    return $c
}
function Save-Choices($c) {
    try { [IO.Directory]::CreateDirectory((Split-Path -Parent $ChoicesFile)) | Out-Null; [IO.File]::WriteAllText($ChoicesFile, ($c | ConvertTo-Json), $Utf8) } catch { }      # (only a convenience)
}
function Get-RoomWarning($gb, $light) {      # nothing, or what to say before two games are started (each took about 12 GB)
    if ($light -or $gb -ge 24) { return "" }
    return "Two games need about 24 GB of free memory, and there are $([Math]::Floor($gb)) GB. They may get slow or close by themselves. Closing other programs helps, and so does `"Lighter graphics`"."
}
# (the tests) start, ready (wait until it runs or gave up), wait <s>, dump, kill <player>, stop (and wait), leave
function Invoke-Steps($steps, $opts, $rects, $mine) {
    $go = { param($until, $max) $end = [DateTime]::Now.AddSeconds($max); do { Step-Games $rects $mine; Start-Sleep -Milliseconds 200 } while (-not (& $until) -and [DateTime]::Now -lt $end) }
    Find-Running
    if ($script:Phase -eq "running") { $script:Opts = $opts }
    foreach ($s in $steps.Split(';')) {
        $a, $b = $s.Split(' ')
        switch ($a) {
            "start" { try { Start-Games $opts { param($m) } } catch { $script:Msg = $_.Exception.Message } }
            "ready" { & $go { $script:Phase -ne "starting" } ($script:ReadyFor * 2 + 10) }
            "wait" { & $go { $false } ([int]$b) }
            "dump" { Write-Host ("#" + (Get-State | ConvertTo-Json -Compress -Depth 4)) }
            "kill" { $script:Players[[int]$b].proc.Kill() }
            "stop" { Stop-Games; & $go { $script:Phase -eq "idle" } ($script:CloseFor + 15) }
            "leave" { return }
        }
    }
}

# ---- one step, without the window ------------------------------------------------------------------------------------
$script:Game = if ($GameDir) { $GameDir.TrimEnd('\', '/') } else { Find-Game }
if ($NoWindow) {
    try {
        if ($Do -eq "name") { Write-Host ([bool](Test-SteamName $Name)); exit 0 }
        if ($Do -eq "user") { Write-Host (Get-UserNumber $Name); exit 0 }
        if ($Do -eq "rects") {
            $b = @(foreach ($m in $Bounds.Split(';')) { , @($m.Split(',') | ForEach-Object { [int]$_ }) })
            Write-Host ((Get-Rects $Layout $b | ForEach-Object { $_ -join ',' }) -join ' '); exit 0
        }
        if (-not $script:Game -or -not (Test-Path -LiteralPath (Join-Path $script:Game "re8.exe"))) { Stop-With "Resident Evil Village (Steam) was not found. Is it installed through Steam?" }
        switch ($Do) {
            "prepare" { Update-Copy 1; Update-Copy 2 }
            "saves" { Copy-Saves -Again:$Again; Register-SteamFiles }
            "play" {
                $b = @(foreach ($m in $Bounds.Split(';')) { if ($m) { , @($m.Split(',') | ForEach-Object { [int]$_ }) } })
                $mine = $b.Count -gt 0      # (a test's own little place: nothing is put in front of what the player is doing)
                if (-not $mine) { [SplitWin]::RealPixels(); $b = @(Get-Monitors | ForEach-Object { , $_ }) }
                Invoke-Steps $Steps @{ inputs = $Inputs.Split(','); fps = $Fps; light = [bool]$Light; sound = "p1" } @(Get-Rects $Layout $b) $mine
            }
            "choices" { Write-Host (Get-Choices | ConvertTo-Json -Compress) }
            "room" { Write-Host (Get-RoomWarning ([double]$Name) ([bool]$Light)) }
            "check" { Test-Ready $Inputs.Split(',') }
            "remove" { Remove-Copies }
            "steam" { Invoke-SteamFiles }
            default { Stop-With "split-screen.ps1: -Do prepare, saves, check, remove, steam, play, rects or name" }
        }
        exit 0
    } catch {
        if ($_.Exception -is [SplitError]) { Write-Host $_.Exception.Message } else { Write-Host "Something went wrong: $($_.Exception.Message) ($($_.InvocationInfo.ScriptLineNumber))" }
        exit 1
    }
}

# ---- the window ------------------------------------------------------------------------------------------------------
[SplitWin]::RealPixels()
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[Windows.Forms.Application]::EnableVisualStyles()
$Title = "Village split screen"
function Show-Box($text, $buttons = "OK", $icon = "Information") { return [Windows.Forms.MessageBox]::Show($script:Form, $text, $Title, $buttons, $icon) }
$only = $null
try {
    $script:Form = $null
    if (-not $TestPicture) {
        $mine = $false; $only = New-Object Threading.Mutex $true, "Local\village-coop-split-screen", ([ref]$mine)
        if (-not $mine) { Show-Box "Split screen is already open. Look for it in the taskbar." | Out-Null; exit 0 }
    }
    if (-not $script:Game -or -not (Test-Path -LiteralPath (Join-Path $script:Game "re8.exe"))) {
        Show-Box "Resident Evil Village (Steam) was not found. Is it installed through Steam?" "OK" "Warning" | Out-Null; exit 1
    }
    $g = [Drawing.Graphics]::FromHwnd([IntPtr]::Zero); $Dpi = $g.DpiX / 96; $g.Dispose()
    function Px($n) { return [int][Math]::Round($n * $Dpi) }
    $c = Get-Choices; $script:Busy = $false; $script:Leaving = $false; $script:Seen = @($false, $false)
    $form = New-Object Windows.Forms.Form; $script:Form = $form
    $form.Text = $Title; $form.FormBorderStyle = "FixedSingle"; $form.MaximizeBox = $false; $form.StartPosition = "CenterScreen"
    $form.Font = New-Object Drawing.Font "Segoe UI", 9.75; $form.ClientSize = New-Object Drawing.Size (Px 520), (Px 356)
    try { $form.Icon = [Drawing.Icon]::ExtractAssociatedIcon((Join-Path $script:Game "re8.exe")) } catch { }
    function Add-Label($text, $x, $y, $w, $h = 22) {
        $l = New-Object Windows.Forms.Label; $l.Text = $text; $l.SetBounds((Px $x), (Px $y), (Px $w), (Px $h)); $form.Controls.Add($l); return $l
    }
    # a list to pick from: $items is pairs of value, text
    function Add-Pick($x, $y, $w, $items, $now, $said) {
        $b = New-Object Windows.Forms.ComboBox; $b.DropDownStyle = "DropDownList"; $b.SetBounds((Px $x), (Px $y), (Px $w), (Px 26)); $b.AccessibleName = $said
        $b.Tag = @($items | ForEach-Object { $_[0] }); foreach ($i in $items) { $b.Items.Add($i[1]) | Out-Null }
        $b.SelectedIndex = [Math]::Max(0, [array]::IndexOf([object[]]$b.Tag, $now)); $form.Controls.Add($b); return $b
    }
    function Add-Button($text, $x, $y, $w, $h, $do) {
        $b = New-Object Windows.Forms.Button; $b.Text = $text; $b.SetBounds((Px $x), (Px $y), (Px $w), (Px $h)); $b.Add_Click($do); $form.Controls.Add($b); return $b
    }
    function Get-Pick($b) { return @($b.Tag)[$b.SelectedIndex] }
    $mons = @(Get-Monitors)
    $who = @(@("keyboard", "Keyboard and mouse"), @("pad", "Controller"))
    Add-Label "Player 1" 20 23 90 | Out-Null; $p1 = Add-Pick 120 20 210 $who $c.p1 "Player 1 plays with"
    Add-Label "Player 2" 20 57 90 | Out-Null; $p2 = Add-Pick 120 54 210 $who $c.p2 "Player 2 plays with"
    $ways = @(@("stacked", "Top and bottom"), @("side", "Side by side")); if ($mons.Count -gt 1) { $ways += , @("monitors", "A monitor each") }
    Add-Label "Screen" 20 91 90 | Out-Null; $lay = Add-Pick 120 88 210 $ways $c.layout "Screen"
    $mon = Add-Pick 340 88 160 @(for ($i = 1; $i -le $mons.Count; $i++) { , @($i, $(if ($i -eq 1) { "Main monitor" } else { "Monitor $i" })) }) $c.monitor "Monitor"
    Add-Label "Frame rate" 20 125 95 | Out-Null; $pickFps = Add-Pick 120 122 90 @($FpsList | ForEach-Object { , @($_, "$_") }) $c.fps "Frame rate"
    $pickLight = New-Object Windows.Forms.CheckBox; $pickLight.Text = "Lighter graphics"; $pickLight.Checked = $c.light; $pickLight.SetBounds((Px 340), (Px 122), (Px 170), (Px 26)); $form.Controls.Add($pickLight)
    Add-Label "Sound" 20 159 90 | Out-Null; $snd = Add-Pick 120 156 380 @(@("p1", "Effects from both, music and voices from player 1"), @("both", "Everything from both")) $c.sound "Sound"
    $say = Add-Label $script:Msg 20 198 480 62
    $start = Add-Button "Start" 270 264 110 36 { Invoke-Click { Start-Click } }
    $stop = Add-Button "Stop" 390 264 110 36 { Invoke-Click { Stop-Games } }
    $btnAgain = Add-Button "Copy my normal saves again..." 20 314 230 30 { Invoke-Click { Copy-Click } }
    $short = Add-Button "Put a shortcut on the desktop" 270 314 230 30 { Invoke-Click { Shortcut-Click } }
    $form.AcceptButton = $start
    # one keyboard: whoever picks it, the other gets a controller
    $p1.Add_SelectedIndexChanged({ if ((Get-Pick $p1) -eq "keyboard") { $p2.SelectedIndex = 1 } })
    $p2.Add_SelectedIndexChanged({ if ((Get-Pick $p2) -eq "keyboard") { $p1.SelectedIndex = 1 } })
    function Read-Window {
        return [ordered]@{ p1 = (Get-Pick $p1); p2 = (Get-Pick $p2); layout = (Get-Pick $lay); monitor = (Get-Pick $mon); fps = (Get-Pick $pickFps); light = $pickLight.Checked; sound = (Get-Pick $snd) }
    }
    function Get-Opts { $w = Read-Window; return @{ inputs = @($w.p1, $w.p2); fps = $w.fps; light = $w.light; sound = $w.sound } }
    function Get-Places {
        $now = @(Get-Monitors); $w = Read-Window
        if ($w.layout -eq "monitors" -and $now.Count -gt 1) { return Get-Rects "monitors" $now }
        $m = if ($w.monitor -le $now.Count) { $now[$w.monitor - 1] } else { $now[0] }
        return Get-Rects $(if ($w.layout -eq "side") { "side" } else { "stacked" }) @(, $m)
    }
    function Show-Say($m) { $say.Text = $m; $say.Refresh() }
    # a button's work: nothing else can be pressed meanwhile, and what goes wrong is said
    function Invoke-Click($do) {
        if ($script:Busy) { return }
        $script:Busy = $true; Show-State
        try { & $do } catch {
            $script:Msg = if ($_.Exception -is [SplitError]) { $_.Exception.Message } else { "Something went wrong: $($_.Exception.Message)" }
        } finally { $script:Busy = $false; Show-State }
    }
    $script:Pump = { [Windows.Forms.Application]::DoEvents() }
    function Start-Click {
        $w = Read-Window; Save-Choices $w
        if (-not (Test-Alive 1) -and -not (Test-Alive 2)) {
            $warn = Get-RoomWarning ([SplitWin]::FreeGB()) $w.light
            if ($warn) {
                $a = Show-Box "$warn`n`nTurn on Lighter graphics?" "YesNoCancel" "Warning"
                if ($a -eq "Cancel") { return }
                if ($a -eq "Yes") { $pickLight.Checked = $true; Save-Choices (Read-Window) }
            }
        }
        Start-Games (Get-Opts) { param($m) $script:Msg = $m; Show-Say $m; [Windows.Forms.Application]::DoEvents() }
    }
    function Copy-Click {
        if (-not (Test-Ours (Get-CopyDir 1) 1)) { $script:Msg = "Your normal saves are copied by themselves at the first Start."; return }
        Test-Ready @("keyboard", "pad")
        if ((Show-Box "Start split screen over from your normal saves as they are now?`n`nPlayer 1's split-screen saves are replaced. They are backed up first, in the `"$BackupDir`" folder of player 1's copy of the game. Your normal saves aren't changed." "YesNo" "Question") -ne "Yes") { return }
        Show-Say "Copying your saves..."
        Copy-Saves -Again; Register-SteamFiles
        $script:Msg = "Done: split screen now starts from your normal saves."
    }
    function Shortcut-Click {
        $sh = New-Object -ComObject WScript.Shell
        $s = $sh.CreateShortcut((Join-Path ([Environment]::GetFolderPath("Desktop")) "$Title.lnk"))
        $s.TargetPath = Join-Path $PSScriptRoot "Split screen.cmd"; $s.WorkingDirectory = $PSScriptRoot; $s.WindowStyle = 7; $s.IconLocation = (Join-Path $script:Game "re8.exe") + ",0"
        $s.Save()
        $script:Msg = "The shortcut is on your desktop. It needs this folder to stay where it is: $PSScriptRoot"
    }
    function Show-State {
        $a = (Test-Alive 1), (Test-Alive 2); $on = $a[0] -or $a[1] -or $script:Phase -eq "starting"
        foreach ($b in $p1, $p2, $pickLight) { $b.Enabled = -not $script:Busy -and -not $on }
        $mon.Enabled = $mons.Count -gt 1 -and (Get-Pick $lay) -ne "monitors"
        $start.Enabled = -not $script:Busy -and "idle", "running" -contains $script:Phase -and -not ($a[0] -and $a[1])
        $start.Text = if ($a[0] -and -not $a[1] -and $script:Phase -eq "running") { "Start player 2" } elseif ($a[1] -and -not $a[0] -and $script:Phase -eq "running") { "Start player 1" } else { "Start" }
        $stop.Enabled = -not $script:Busy -and $on -and $script:Phase -ne "stopping"
        $btnAgain.Enabled = $short.Enabled = -not $script:Busy -and -not $on
        if ($say.Text -ne $script:Msg) { $say.Text = $script:Msg }
    }
    function Step-Window {
        if ($script:Busy) { return }
        $places = @(Get-Places)
        if ($null -ne $script:Opts) { $script:Opts = Get-Opts }
        $before = $script:FrontDone
        Step-Games $places $false
        if ($script:FrontDone -and -not $before) { $form.WindowState = "Minimized" }
        # a game that went by itself: this window shows in its empty half, without taking the keyboard
        foreach ($n in 1, 2) {
            $a = Test-Alive $n
            if ($script:Seen[$n - 1] -and -not $a -and $script:Phase -eq "running") {
                $r = $places[$n - 1]; [SplitWin]::ShowQuietly($form.Handle, ($r[0] + [Math]::Max(0, ($r[2] - $form.Width) / 2)), ($r[1] + [Math]::Max(0, ($r[3] - $form.Height) / 2)))
            }
            $script:Seen[$n - 1] = $a
        }
        Show-State
        if ($script:Leaving -and $script:Phase -eq "idle") { $form.Close() }
    }
    $timer = New-Object Windows.Forms.Timer; $timer.Interval = 250
    $timer.Add_Tick({ try { Step-Window } catch { $script:Msg = "Something went wrong: $($_.Exception.Message)"; $say.Text = $script:Msg } })
    $form.Add_FormClosing({
        param($s, $e)
        if ($script:Busy) { $e.Cancel = $true; return }
        Save-Choices (Read-Window)
        if ($script:Phase -eq "idle" -or $e.CloseReason -eq "WindowsShutDown") { return }
        if ($script:Leaving) { $e.Cancel = $true; return }
        $a = Show-Box "The games are still open. Close them too?`n`nYes: close them. (What you haven't saved in the game is lost.)`nNo: leave them open. You can open Split screen again later." "YesNoCancel" "Question"
        if ($a -eq "Yes") { $e.Cancel = $true; $script:Leaving = $true; Stop-Games }
        elseif ($a -eq "No" -and $script:Phase -ne "starting") { foreach ($n in 1, 2) { if (Test-Alive $n) { [SplitWin]::Top([SplitWin]::Biggest($script:Players[$n].proc.Id), $false) } } }
        else { $e.Cancel = $true; if ($a -eq "No") { $script:Msg = "Please wait until both games are open." } }
    })
    Find-Running
    if ($script:Phase -eq "running") { $script:Opts = Get-Opts; $script:FrontDone = $true }
    Show-State
    if ($TestPicture) {
        $form.StartPosition = "Manual"; $form.Location = New-Object Drawing.Point -4000, 0; $form.ShowInTaskbar = $false; $form.Show(); [Windows.Forms.Application]::DoEvents()
        $bmp = New-Object Drawing.Bitmap $form.Width, $form.Height; $form.DrawToBitmap($bmp, (New-Object Drawing.Rectangle 0, 0, $form.Width, $form.Height)); $bmp.Save($TestPicture); $script:Phase = "idle"; $form.Dispose(); exit 0
    }
    $timer.Start()
    [Windows.Forms.Application]::Run($form)
} catch {
    if ($TestPicture) { Write-Host $_.Exception.Message $_.InvocationInfo.PositionMessage; exit 1 }
    [Windows.Forms.MessageBox]::Show("Something went wrong: $($_.Exception.Message)`n(line $($_.InvocationInfo.ScriptLineNumber))", $Title) | Out-Null
    exit 1
} finally { if ($only) { $only.Dispose() } }
