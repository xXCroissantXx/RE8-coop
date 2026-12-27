"""test_installers.py (dev): the release packages and their installers, run for real against stand-in game folders.

    python -I dev/test_installers.py              every group
    python -I dev/test_installers.py pkg          one group (pkg, win or lin)

pkg  the packages python -I dev/build_zip.py made: each carries REFramework in bundled/ (and .NET only when
     build_zip.py's BUNDLE_DOTNET is True) and nothing of the other platform, its installer pins the hash of every
     third-party file it may use, the mod's files are the repo's byte for byte.
win  the unpacked Windows zip's Install.cmd / install-village-coop.ps1 (-NoPause, stdin closed unless a test answers
     a question) against temp folders with an empty re8.exe: fresh install, the same version again, updates from
     older installs, the .NET installer cancelled or failing, run from inside the zip, another mod's dinput8.dll,
     a damaged bundled .NET installer, a friend's SteamID given, uninstall. Microsoft's .NET installer is never
     started: when this PC lacks .NET 10, every run gets -TestNoDotnet (the installer then only acts out the step).
lin  the unpacked Linux tar's install-linux.sh, run with Git Bash on Windows (bash on Linux), against stand-in Steam
     libraries (steamapps/common/<game>/re8.exe and steamapps/compatdata/1196590/pfx/drive_c): fresh install found
     through the library, the same version again, an update from v0.3, no Proton prefix yet, a damaged .NET zip,
     another mod's dinput8.dll, run from inside the archive, a friend's SteamID given, uninstall.
     Microsoft's files are fed through -ZipDir / --zip-dir from dist/cache, so no test downloads anything.

Prints PASS / FAIL lines and "<group> n/m"; exits 1 when anything failed.
"""
import hashlib, json, os, re, shutil, subprocess, sys, tarfile, tempfile, zipfile
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
with open(os.path.join(ROOT, "reframework", "autorun", "coop8_menu.lua"), encoding="utf-8") as f:
    VERSION = re.search(r'local VERSION = "([0-9.]+)"', f.read()).group(1)
NAME = "village-coop-v" + VERSION
DIST = os.environ.get("COOP8_DIST") or os.path.join(ROOT, "dist")
ZIP = os.path.join(DIST, NAME + ".zip")
TGZ = os.path.join(DIST, NAME + "-linux.tar.gz")
WIN_FILES = ["Install.cmd", "Uninstall.cmd", "install-village-coop.ps1", "split-screen.ps1", "INSTALL.txt", "THIRD-PARTY.txt"]
LIN_FILES = ["install-linux.sh", "uninstall-linux.sh", "INSTALL.txt", "THIRD-PARTY.txt"]
with open(os.path.join(ROOT, "dev", "build_zip.py"), encoding="utf-8") as f:
    BUNDLE_DOTNET = re.search(r"^BUNDLE_DOTNET = (True|False)$", f.read(), re.M).group(1) == "True"
CACHE = os.path.join(ROOT, "dist", "cache")       # build_zip.py downloads every third-party file there
NET_EXE, NET_ZIP = "dotnet-runtime-10.0.15-win-x64.exe", "dotnet-runtime-10.0.15-win-x64.zip"
WIN_BUNDLED = ["REFramework.zip", "csharp-api.zip"] + ([NET_EXE] if BUNDLE_DOTNET else [])
LIN_BUNDLED = ["REFramework.zip", "csharp-api.zip"] + ([NET_ZIP] if BUNDLE_DOTNET else [])
MOD = ["README.md", "LICENSE", "LICENSE.molded-together", "reframework/data/coopnet_config.json",
       "reframework/plugins/source/CoopNet.cs"]
MOD += ["reframework/autorun/" + f for f in sorted(os.listdir(os.path.join(ROOT, "reframework", "autorun"))) if f.endswith(".lua")]
OURS = [m for m in MOD if m.startswith("reframework/autorun/")] + ["reframework/plugins/source/CoopNet.cs"]
OUR_DINPUT = "02fbd5fd044106e3bd95449d753f59682976c5173ee257f5a96314a9f9bf865b"   # dinput8.dll in REFramework.zip
GAME = "Resident Evil Village BIOHAZARD VILLAGE"
PEER = "76561198000000002"                       # a made-up SteamID64 for the tests
OTHER_DINPUT = b"another mod's dinput8.dll"
# The REFramework of village-coop v0.5.19 and older (nightly-01433). An update from there must not ask, nor call it another mod's.
# The file is 22 MB: a stand-in takes its place, in a copy of the package whose installers carry the stand-in's hash for it.
OLD_DINPUT_SHA, OLD_DINPUT = "cb1acc11be71184be1eb5c29ccea2db156a55eee861686b71bbc522865d2c98a", b"the REFramework of v0.5.19"


def with_old(pkg, to):
    shutil.copytree(pkg, to)
    for f in ("install-village-coop.ps1", "install-linux.sh"):
        p = os.path.join(to, f)
        if os.path.isfile(p):
            with open(p, "rb") as fh:
                b = fh.read()
            with open(p, "wb") as fh:
                fh.write(b.replace(OLD_DINPUT_SHA.encode(), hashlib.sha256(OLD_DINPUT).hexdigest().encode()))
    return to
VERSION_FILE = "reframework/data/village-coop-version.txt"
CONFIG = "reframework/data/coopnet_config.json"
NET_SETTINGS = "reframework/plugins/REFramework.NET.settings.json"    # REFramework.NET's own (its console window)
HIDDEN, SHOWN = b'{"ShowConsole":false}', b'{"ShowConsole":true}'


class Report:
    def __init__(self, name):
        self.name, self.rows = name, []

    def check(self, label, ok, detail=""):
        self.rows.append(bool(ok))
        print(("PASS " if ok else "FAIL ") + label + ("" if ok or not detail else ": " + str(detail)), flush=True)


def repo(f):
    with open(os.path.join(ROOT, f), "rb") as fh:
        return fh.read()


def pinned(data, installer_text):
    """True when the installer text carries this file's SHA-256 or SHA-512."""
    return hashlib.sha256(data).hexdigest() in installer_text or hashlib.sha512(data).hexdigest() in installer_text


def crlf(data):
    return data.count(b"\n") > 0 and data.count(b"\n") == data.count(b"\r\n")


def check_package(r, label, files, read, plat_files, bundled, net, foreign, installer, eol_ok, install_words):
    """Shared checks for one package: files maps the path inside the top folder to its member, read(member) -> bytes."""
    want = set(plat_files + MOD + ["bundled/" + b for b in bundled])
    r.check(f"{label}: installer, INSTALL.txt, THIRD-PARTY.txt, the mod and bundled/", want <= set(files),
            "missing " + str(sorted(want - set(files))))
    extra = sorted(f for f in files if f.endswith(foreign))
    r.check(f"{label}: nothing of the other platform", not extra, extra)
    inst = read(files[installer]).decode("ascii", "replace") if installer in files else ""
    present = [b for b in bundled if "bundled/" + b in files]
    unpinned = [b for b in present if not pinned(read(files["bundled/" + b]), inst)]
    r.check(f"{label}: {installer} pins the hash of every bundled file", inst and present == bundled and not unpinned,
            unpinned or "no installer or bundled files")
    with open(os.path.join(CACHE, net), "rb") as fh:
        r.check(f"{label}: {installer} pins the hash of Microsoft's {net}", inst and pinned(fh.read(), inst))
    if not BUNDLE_DOTNET:
        r.check(f"{label}: Microsoft's .NET is not redistributed in it", not [f for f in files if "dotnet-runtime" in f])
    txt = read(files["INSTALL.txt"]) if "INSTALL.txt" in files else b""
    words = [w for w in [VERSION] + install_words if w.encode() not in txt]
    r.check(f"{label}: INSTALL.txt names the version and the steps", txt and not words and eol_ok(txt), words or "line ends")
    third = read(files["THIRD-PARTY.txt"]) if "THIRD-PARTY.txt" in files else b""
    r.check(f"{label}: THIRD-PARTY.txt names REFramework and .NET with their licences",
            all(w in third for w in (b"REFramework", b".NET", b"MIT", b"Copyright (c) 2019 praydog", b"Microsoft")))
    parts = [w for w in (b"Microsoft.CodeAnalysis", b"Hexa.NET.ImGui", b"HexaGen.Runtime", b"Ijwhost.dll",
                         b"Copyright (c) 2022 Juna Meinhold", b"Copyright (c) 2023 Juna Meinhold",
                         b"Copyright (c) .NET Foundation and Contributors") if w not in third]
    r.check(f"{label}: THIRD-PARTY.txt names what REFramework's C# add-on carries, with their notices", not parts, parts)
    differ = [m for m in MOD if m in files and read(files[m]) != repo(m)]
    r.check(f"{label}: the mod's files are the repo's, byte for byte", not differ, differ)
    scripts = [f for f in plat_files if f.endswith((".cmd", ".ps1", ".sh"))]
    stale = [f for f in scripts if f not in files
             or read(files[f]).replace(b"\r\n", b"\n") != repo(f).replace(b"\r\n", b"\n")]
    r.check(f"{label}: the installer scripts are the repo's (no stale build)", not stale, stale)


def group_pkg(r):
    if not os.path.isfile(ZIP):
        r.check("Windows zip built", False, ZIP + " is missing (python -I dev/build_zip.py)")
    else:
        with zipfile.ZipFile(ZIP) as z:
            names = [n for n in z.namelist() if not n.endswith("/")]
            r.check(f"Windows zip: one top folder {NAME}/", all(n.startswith(NAME + "/") for n in names))
            files = {n[len(NAME) + 1:]: n for n in names if n.startswith(NAME + "/")}
            check_package(r, "Windows zip", files, z.read, WIN_FILES, WIN_BUNDLED, NET_EXE, (".sh", "-win-x64.zip"),
                          "install-village-coop.ps1", crlf, ["Extract All", "Install.cmd", "-linux.tar.gz"])
            r.check("Windows zip: no launcher of its own for split screen", not [f for f in files if "Split screen" in f] and b"Split screen.cmd" not in b"".join(z.read(files[f]) for f in files if f.endswith((".md", ".txt", ".ps1", ".cmd"))))
            third = z.read(files["THIRD-PARTY.txt"]) if "THIRD-PARTY.txt" in files else b""
            r.check("Windows zip: THIRD-PARTY.txt credits re7mp for split screen", b"re7mp" in third and b"Copyright (c) 2026 kingkiller1195" in third)
            for c in ("Install.cmd", "Uninstall.cmd", "install-village-coop.ps1", "split-screen.ps1"):
                data = z.read(files[c]) if c in files else b""
                ok = data and data.isascii() and (crlf(data) or not c.endswith(".cmd"))
                r.check(f"Windows zip: {c} is ASCII" + (" with CRLF line ends" if c.endswith(".cmd") else ""), ok)
            stored = [b for b in WIN_BUNDLED if "bundled/" + b in files
                      and z.getinfo(files["bundled/" + b]).compress_type == zipfile.ZIP_STORED]
            r.check("Windows zip: bundled files stored as they are", stored == WIN_BUNDLED, stored)
        print(f"  {os.path.basename(ZIP)}: {os.path.getsize(ZIP) / 1e6:.1f} MB")
    if not os.path.isfile(TGZ):
        r.check("Linux tar built", False, TGZ + " is missing (python -I dev/build_zip.py)")
    else:
        with tarfile.open(TGZ) as t:
            members = [m for m in t.getmembers() if m.isfile()]
            r.check(f"Linux tar: one top folder {NAME}/", all(m.name.startswith(NAME + "/") for m in members))
            files = {m.name[len(NAME) + 1:]: m for m in members if m.name.startswith(NAME + "/")}
            check_package(r, "Linux tar", files, lambda m: t.extractfile(m).read(), LIN_FILES, LIN_BUNDLED, NET_ZIP,
                          (".cmd", ".ps1", ".exe"), "install-linux.sh", lambda d: b"\r" not in d,
                          ["install-linux.sh", 'WINEDLLOVERRIDES="dinput8=n,b" %command%'])
            notx = [s for s in ("install-linux.sh", "uninstall-linux.sh") if s in files and not files[s].mode & 0o111]
            r.check("Linux tar: the .sh scripts are executable", not notx, notx)
        print(f"  {os.path.basename(TGZ)}: {os.path.getsize(TGZ) / 1e6:.1f} MB")


def at(game, rel):
    return os.path.join(game, *rel.split("/"))


def put(game, rel, data):
    os.makedirs(os.path.dirname(at(game, rel)), exist_ok=True)
    with open(at(game, rel), "wb") as f:
        f.write(data)


def get(game, rel):
    if not os.path.isfile(at(game, rel)):
        return None
    with open(at(game, rel), "rb") as f:
        return f.read()


def fake_game(base, name, dinput=None):
    """a stand-in game folder: <base>/<name>/Resident Evil Village BIOHAZARD VILLAGE with an empty re8.exe"""
    g = os.path.join(base, name, GAME)
    os.makedirs(g)
    put(g, "re8.exe", b"")
    if dinput is not None:
        put(g, "dinput8.dll", dinput)
    return g


def only_exe(game):
    return os.listdir(game) == ["re8.exe"]


def tail(out, n=6):
    return " | ".join(out.strip().splitlines()[-n:])


def has_net10():
    pf = os.environ.get("ProgramW6432") or os.environ.get("ProgramFiles") or r"C:\Program Files"
    d = os.path.join(pf, "dotnet", "shared", "Microsoft.NETCore.App")
    return os.path.isdir(d) and any(n.startswith("10.") for n in os.listdir(d))


def run(cmd, stdin=b"", env=None, cwd=None):
    p = subprocess.run(cmd, input=stdin, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=900, cwd=cwd,
                       env=None if env is None else dict(os.environ, **env))
    return p.returncode, p.stdout.decode("utf-8", "replace")


def ps(pkg, game, *args, stdin=b"", env=None):
    """the Windows installer, never starting Microsoft's .NET installer: a run without -TestDotnetExit gets
    -TestDotnetExit 0, so a missing .NET is only acted out even if this PC's check and the installer's disagree"""
    act = [] if "-TestDotnetExit" in args else ["-TestDotnetExit", "0"]
    return run(["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File",
                os.path.join(pkg, "install-village-coop.ps1"), "-GameDir", game, "-NoPause", *args, *act], stdin, env)


def mod_differs(pkg, game):
    return [f for f in OURS if get(game, f) != get(pkg, f)]


def config(game):
    try:
        return json.loads(get(game, CONFIG).decode("utf-8-sig"))
    except Exception:
        return {}


def make_older(game, pkg, version_line):
    """an older install: the package's scripts with an older coop8_menu.lua, an obsolete script, a development
    tool, another mod's script, a friend's SteamID and menu settings"""
    for f in OURS:
        put(game, f, get(pkg, f))
    put(game, "reframework/autorun/coop8_menu.lua", version_line + b"\n-- an older menu\n")
    put(game, "reframework/autorun/coop8_old.lua", b"-- a script an older version had\n")
    put(game, "reframework/autorun/coop8_dev.lua", b"-- a development tool\n")
    put(game, "reframework/autorun/other_mod.lua", b"-- someone else's script\n")
    put(game, CONFIG, json.dumps({"mode": "steam", "peerSteamId": PEER, "sendHz": 30}).encode())
    put(game, "reframework/data/coop8_menu.json", b'{"open_key": 120}')
    put(game, NET_SETTINGS, SHOWN)                      # the player switched REFramework.NET's console on


def group_win(r):
    if not os.path.isfile(ZIP):
        r.check("Windows zip built", False, ZIP + " is missing (python -I dev/build_zip.py)")
        return
    base = tempfile.mkdtemp(prefix="vct-")
    try:
        with zipfile.ZipFile(ZIP) as z:
            z.extractall(os.path.join(base, "pkg"))
        pkg = os.path.join(base, "pkg", NAME)
        with zipfile.ZipFile(os.path.join(pkg, "bundled", "REFramework.zip")) as z:
            ours = z.read("dinput8.dll")
        with zipfile.ZipFile(os.path.join(pkg, "bundled", "csharp-api.zip")) as z:
            addon = [n for n in z.namelist() if not n.endswith("/")]
        net = [] if has_net10() else ["-TestNoDotnet"]      # Microsoft's installer is never started by a test
        net_dir = os.path.join(base, "net")                 # what the installer would download from Microsoft
        os.makedirs(net_dir)
        if not BUNDLE_DOTNET:
            shutil.copy(os.path.join(CACHE, NET_EXE), net_dir)
        zd = ["-ZipDir", net_dir]

        g1 = fake_game(base, "g1")
        code, out = run(["cmd", "/c", os.path.join(pkg, "Install.cmd"), "-GameDir", g1, "-NoPause", *zd,
                         "-TestNoDotnet", "-TestDotnetExit", "0"])
        r.check(f"fresh install through Install.cmd: exit 0, 'Installing village-coop v{VERSION}'",
                code == 0 and f"Installing village-coop v{VERSION}" in out, tail(out))
        d = get(g1, "dinput8.dll")
        r.check("fresh install: REFramework's dinput8.dll and its C# add-on",
                d is not None and hashlib.sha256(d).hexdigest() == OUR_DINPUT and all(get(g1, n) is not None for n in addon))
        r.check("fresh install: the mod's files are the package's", not mod_differs(pkg, g1), mod_differs(pkg, g1))
        cfg = config(g1)
        r.check(f"fresh install: settings in Steam mode with no friend, version file {VERSION}",
                cfg.get("mode") == "steam" and not cfg.get("peerSteamId") and get(g1, VERSION_FILE) == VERSION.encode(),
                (cfg, get(g1, VERSION_FILE)))
        r.check("fresh install: no SteamID question; the .NET step ran (acted out)",
                "Friend's SteamID64" not in out and ".NET 10 runtime installed." in out, tail(out))
        r.check("fresh install: REFramework.NET's console window set to stay hidden", get(g1, NET_SETTINGS) == HIDDEN,
                get(g1, NET_SETTINGS))

        code, out = ps(pkg, g1, *zd, *net)
        r.check(f"the same version again: 'Reinstalling village-coop v{VERSION}', REFramework left as it is",
                code == 0 and f"Reinstalling village-coop v{VERSION}" in out and "already installed" in out, tail(out))
        if not net:
            r.check("this PC's .NET 10 is found and nothing is started",
                    ".NET 10 runtime: found." in out and "Starting Microsoft" not in out, tail(out))

        g2 = fake_game(base, "g2", ours)
        make_older(g2, pkg, b'local VERSION = "0.3"')
        code, out = ps(pkg, g2, *zd, *net)
        r.check(f"update from v0.3: 'Updating village-coop v0.3 -> v{VERSION}', nothing asked, exit 0",
                code == 0 and f"Updating village-coop v0.3 -> v{VERSION}" in out, tail(out))
        r.check("update: the obsolete script and the dev tool removed, another mod's script kept",
                get(g2, "reframework/autorun/coop8_old.lua") is None and get(g2, "reframework/autorun/coop8_dev.lua") is None
                and get(g2, "reframework/autorun/other_mod.lua") is not None
                and "Removed old reframework\\autorun\\coop8_old.lua" in out, tail(out))
        r.check("update: the friend's SteamID and the menu settings kept",
                config(g2).get("peerSteamId") == PEER and get(g2, "reframework/data/coop8_menu.json") == b'{"open_key": 120}',
                config(g2))
        r.check("update: the player's own REFramework.NET console setting kept", get(g2, NET_SETTINGS) == SHOWN,
                get(g2, NET_SETTINGS))
        r.check(f"update: the mod's files are the package's, version file {VERSION}",
                not mod_differs(pkg, g2) and get(g2, VERSION_FILE) == VERSION.encode(), mod_differs(pkg, g2))

        g3 = fake_game(base, "g3", ours)
        make_older(g3, pkg, b"-- no version line (v0.1)")
        code, out = ps(pkg, g3, *zd, *net)
        r.check(f"update from an install without a version: 'Updating village-coop (older version) -> v{VERSION}'",
                code == 0 and f"Updating village-coop (older version) -> v{VERSION}" in out, tail(out))

        g4 = fake_game(base, "g4")
        code, out = ps(pkg, g4, *zd, "-TestNoDotnet", "-TestDotnetExit", "1602")
        r.check(".NET permission declined: the mod is installed, the message says to run Install.cmd again",
                code == 0 and not mod_differs(pkg, g4) and "cancelled" in out and "Install.cmd again" in out, tail(out))
        for exit_code, words, what in ((1223, ["cancelled", "Install.cmd again"], "declined (1223)"),
                                       (1618, ["Another installation"], "another installation running (1618)"),
                                       (3010, [".NET 10 runtime installed.", "restart"], "needing a restart (3010)")):
            gx = fake_game(base, f"gx{exit_code}")
            code, out = ps(pkg, gx, *zd, "-TestNoDotnet", "-TestDotnetExit", str(exit_code))
            r.check(f".NET installer {what}: the mod installed, the right message",
                    code == 0 and not mod_differs(pkg, gx) and all(w in out for w in words), tail(out))
        code, out = ps(pkg, g4, *zd, "-TestNoDotnet", "-TestDotnetExit", "0")
        r.check("Install.cmd again after a declined .NET: tries .NET again",
                code == 0 and "Reinstalling" in out and ".NET 10 runtime installed." in out, tail(out))
        g5 = fake_game(base, "g5")
        code, out = ps(pkg, g5, *zd, "-TestNoDotnet", "-TestDotnetExit", "1603")
        r.check(".NET installer failed: the mod is installed, Microsoft's download page shown",
                code == 0 and not mod_differs(pkg, g5) and "https://dotnet.microsoft.com/download/dotnet/10.0" in out, tail(out))

        # (audit 2026-12-18, E5) a Steam library whose folder name isn't plain ASCII: Steam writes libraryfolders.vdf in
        # UTF-8 without a BOM, which Windows PowerShell's Get-Content reads in the ANSI code page
        steam = os.path.join(base, "steam")
        lib_u = os.path.join(base, "Jeux \u00e9t\u00e9")
        g13 = os.path.join(lib_u, "steamapps", "common", GAME)
        os.makedirs(g13)
        put(g13, "re8.exe", b"")
        os.makedirs(os.path.join(steam, "steamapps"))
        esc = lambda p: p.replace("\\", "\\\\")
        with open(os.path.join(steam, "steamapps", "libraryfolders.vdf"), "w", encoding="utf-8", newline="\n") as f:
            f.write('"libraryfolders"\n{\n\t"0"\n\t{\n\t\t"path"\t\t"%s"\n\t}\n\t"1"\n\t{\n\t\t"path"\t\t"%s"\n\t}\n}\n'
                    % (esc(steam), esc(lib_u)))
        code, out = run(["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File",
                         os.path.join(pkg, "install-village-coop.ps1"), "-TestSteamPath", steam, "-NoPause", *zd, *net,
                         "-TestDotnetExit", "0"])
        r.check("the game in a Steam library with a non-ASCII folder name: found and installed",
                code == 0 and not mod_differs(pkg, g13), tail(out))

        lone = os.path.join(base, "lone")
        os.makedirs(lone)
        shutil.copy(os.path.join(pkg, "install-village-coop.ps1"), lone)
        g6 = fake_game(base, "g6")
        code, out = ps(lone, g6, *zd, *net)
        r.check("the script alone (run inside the zip): 'Extract All' first, exit 1, nothing changed",
                code == 1 and "Extract All" in out and only_exe(g6), tail(out))
        lone2 = os.path.join(base, "lone2")
        os.makedirs(lone2)
        shutil.copy(os.path.join(pkg, "Install.cmd"), lone2)
        code, out = run(["cmd", "/c", os.path.join(lone2, "Install.cmd"), "-GameDir", g6, "-NoPause"])
        r.check("Install.cmd alone (double-clicked inside the zip): 'Extract All' first, then which folder to open",
                code == 1 and "Extract All" in out and "open the village-coop folder" in out, tail(out))

        part = os.path.join(base, "part")                   # a partly extracted package: one script missing
        shutil.copytree(pkg, part)
        os.remove(os.path.join(part, "reframework", "autorun", "coop8_lobby.lua"))
        g12 = fake_game(base, "g12")
        code, out = ps(part, g12, *zd, *net)
        r.check("a partly extracted package (a script missing): 'Extract All' again, exit 1, nothing changed",
                code == 1 and "Extract All" in out and only_exe(g12), tail(out))
        part2 = os.path.join(base, "part2")                 # a bundled file missing (extraction, antivirus)
        shutil.copytree(pkg, part2)
        os.remove(os.path.join(part2, "bundled", "csharp-api.zip"))
        g13 = fake_game(base, "g13")
        code, out = ps(part2, g13, *zd, *net)
        r.check("a bundled file missing: says so, exit 1, nothing changed, nothing downloaded",
                code == 1 and "bundled\\csharp-api.zip is missing" in out and "Downloading" not in out
                and only_exe(g13), tail(out))

        g7 = fake_game(base, "g7", OTHER_DINPUT)
        code, out = ps(pkg, g7, *zd, *net, stdin=b"n\r\n")
        r.check("another mod's dinput8.dll, answer n: stops, nothing changed",
                code == 1 and "nothing was changed" in out and get(g7, "dinput8.dll") == OTHER_DINPUT
                and sorted(os.listdir(g7)) == ["dinput8.dll", "re8.exe"], tail(out))
        g7b = fake_game(base, "g7b", OTHER_DINPUT)
        code, out = ps(pkg, g7b, *zd, *net)                 # stdin closed: nobody answers
        r.check("another mod's dinput8.dll, nobody answers (stdin closed): stops, nothing changed",
                code == 1 and "nothing was changed" in out and get(g7b, "dinput8.dll") == OTHER_DINPUT
                and sorted(os.listdir(g7b)) == ["dinput8.dll", "re8.exe"], tail(out))
        g8 = fake_game(base, "g8", OTHER_DINPUT)
        code, out = ps(pkg, g8, *zd, *net, stdin=b"y\r\n")
        d = get(g8, "dinput8.dll")
        r.check("another mod's dinput8.dll, answer y: replaced, the old one kept as dinput8.dll.backup",
                code == 0 and d is not None and hashlib.sha256(d).hexdigest() == OUR_DINPUT
                and get(g8, "dinput8.dll.backup") == OTHER_DINPUT, tail(out))

        pold = with_old(pkg, os.path.join(base, "pold"))
        g8o = fake_game(base, "g8o", OLD_DINPUT)
        code, out = ps(pold, g8o, *zd, *net)                # stdin closed: a question would stop it
        d = get(g8o, "dinput8.dll")
        r.check("updating from v0.5.19: its REFramework replaced by the new one, no question, no backup",
                code == 0 and d is not None and hashlib.sha256(d).hexdigest() == OUR_DINPUT and "another mod" not in out
                and get(g8o, "dinput8.dll.backup") is None and not mod_differs(pkg, g8o), tail(out))
        g8u = fake_game(base, "g8u", OLD_DINPUT)
        code, out = ps(pold, g8u, "-Uninstall")
        r.check("uninstall with v0.5.19's REFramework still there: removed", code == 0 and get(g8u, "dinput8.dll") is None, tail(out))

        # (audit 2026-12-18, E18) a second other dinput8.dll later: the first backup kept, the new one beside it; uninstall
        # says where they are
        put(g8, "dinput8.dll", OTHER_DINPUT + b" 2")
        code, out = ps(pkg, g8, *zd, *net, stdin=b"y\r\n")
        r.check("a second other dinput8.dll, answer y: the first backup kept, the new one kept as dinput8.dll.backup2",
                code == 0 and get(g8, "dinput8.dll.backup") == OTHER_DINPUT
                and get(g8, "dinput8.dll.backup2") == OTHER_DINPUT + b" 2" and "dinput8.dll.backup2" in out, tail(out))
        code, out = ps(pkg, g8, "-Uninstall")
        r.check("uninstall with backups: they are left and named",
                code == 0 and get(g8, "dinput8.dll.backup") == OTHER_DINPUT and "dinput8.dll.backup2" in out
                and "dinput8.dll.backup," in out, tail(out))

        if BUNDLE_DOTNET:                                   # damage the bundled installer in a copy of the package
            script_dir = os.path.join(base, "bad")
            shutil.copytree(pkg, script_dir)
            exe, extra = os.path.join(script_dir, "bundled", NET_EXE), zd
        else:                                               # or the one "downloaded" (given with -ZipDir)
            script_dir, bad_net = pkg, os.path.join(base, "badnet")
            shutil.copytree(net_dir, bad_net)
            exe, extra = os.path.join(bad_net, NET_EXE), ["-ZipDir", bad_net]
        with open(exe, "r+b") as f:
            f.seek(os.path.getsize(exe) // 2)
            b = f.read(1)
            f.seek(-1, 1)
            f.write(bytes([b[0] ^ 0xFF]))
        g9 = fake_game(base, "g9")
        code, out = ps(script_dir, g9, *extra, "-TestNoDotnet")
        r.check("a damaged bundled .NET installer: 'damaged', exit 1, nothing changed, never started",
                code == 1 and "damaged" in out and only_exe(g9) and "Starting Microsoft" not in out, tail(out))

        g11 = fake_game(base, "g11")
        put(g11, "reframework", b"a file where the reframework folder goes")
        tdir = os.path.join(base, "temp11")
        os.makedirs(tdir)
        code, out = ps(pkg, g11, *zd, "-TestNoDotnet", env={"TEMP": tdir, "TMP": tdir})
        r.check("an unexpected error (reframework is a file): 'Something went wrong', exit 1, temp folder removed",
                code == 1 and "Something went wrong" in out
                and not [n for n in os.listdir(tdir) if n.startswith("village-coop-")], tail(out))

        g10 = fake_game(base, "g10")
        code, out = ps(pkg, g10, *zd, *net, "-FriendId", "12345")
        r.check("-FriendId that isn't a SteamID64: exit 1, nothing changed", code == 1 and only_exe(g10), tail(out))
        code, out = ps(pkg, g10, *zd, *net, "-FriendId", PEER)
        r.check("-FriendId <SteamID64>: saved as the friend", code == 0 and config(g10).get("peerSteamId") == PEER, tail(out))

        # split screen's copies beside the game: gone with the mod, but for the notes that belong to their saves; a folder that
        # only has the name isn't touched
        c1, c2 = g1 + " - split screen player 2", g1 + " - split screen player 1"
        helper = "reframework/village-coop/split-screen.ps1"
        r.check("installed: split screen's helper", get(g1, helper) == get(pkg, "split-screen.ps1"))
        put(g1, helper, b"an older one"); code, out = ps(pkg, g1, *zd, *net)
        r.check("updated: the new helper", code == 0 and get(g1, helper) == get(pkg, "split-screen.ps1"), tail(out))
        for f in ("village-coop-split-copy.txt", "re8.exe", "dinput8.dll", "reframework/autorun/coop8_menu.lua", "reframework/data/coop8_kit.txt"):
            put(c1, f, b"player=2\r\n")
        put(c2, "holiday.jpg", b"mine")
        put(g1, "reframework/autorun/coop8_old.lua", b"-- left by an older version\n")
        put(g1, "reframework/autorun/other_mod.lua", b"-- someone else's script\n")
        code, out = ps(pkg, g1, *zd, "-Uninstall")
        left = [f for f in OURS + [VERSION_FILE, "dinput8.dll", "reframework/autorun/coop8_old.lua"] if get(g1, f) is not None]
        r.check("uninstall: the mod's files, old coop8 scripts, the version file and dinput8.dll removed",
                code == 0 and not left, left or tail(out))
        have = sorted(os.path.relpath(os.path.join(d, f), c1).replace(os.sep, "/") for d, _, fs in os.walk(c1) for f in fs)
        r.check("uninstall: split screen's copy gone but for its notes, and where its saves are is said",
                have == ["reframework/data/coop8_kit.txt", "village-coop-split-copy.txt"] and "win64_save_split2" in out, have or tail(out))
        r.check("uninstall: the helper gone, and its empty folder", get(g1, helper) is None and not os.path.exists(os.path.join(g1, "reframework", "village-coop")))
        r.check("uninstall: a folder that isn't split screen's left", os.path.isfile(os.path.join(c2, "holiday.jpg")))
        r.check("uninstall: the settings and another mod's script left", get(g1, CONFIG) is not None
                and get(g1, "reframework/autorun/other_mod.lua") is not None)
    finally:
        shutil.rmtree(base, ignore_errors=True)


def git_bash():
    """bash to run install-linux.sh with: Git Bash on Windows (never WSL's bash.exe), bash elsewhere"""
    if os.name != "nt":
        return shutil.which("bash")
    for p in (r"C:\Program Files\Git\bin\bash.exe", r"C:\Program Files (x86)\Git\bin\bash.exe"):
        if os.path.isfile(p):
            return p
    return None


def fwd(path):
    return path.replace("\\", "/")


def fake_library(base, name, prefix=True, dinput=None):
    """a stand-in Steam library <base>/<name>: steamapps/common/<game> with an empty re8.exe, and the game's Proton
    prefix steamapps/compatdata/1196590/pfx/drive_c (prefix=False: the game was never started)"""
    lib = os.path.join(base, name)
    g = os.path.join(lib, "steamapps", "common", GAME)
    os.makedirs(g)
    put(g, "re8.exe", b"")
    if dinput is not None:
        put(g, "dinput8.dll", dinput)
    pfx = os.path.join(lib, "steamapps", "compatdata", "1196590", "pfx")
    if prefix:
        os.makedirs(os.path.join(pfx, "drive_c"))
    return lib, g, pfx


def prefix_net(pfx):
    """a whole .NET 10 runtime in the prefix: hostfxr.dll, and a 10.x folder with every file its deps.json names"""
    dn = os.path.join(pfx, "drive_c", "Program Files", "dotnet")
    d = os.path.join(dn, "shared", "Microsoft.NETCore.App")
    fxr = os.path.join(dn, "host", "fxr")
    if not (os.path.isdir(d) and os.path.isdir(fxr)
            and any(os.path.isfile(os.path.join(fxr, v, "hostfxr.dll")) for v in os.listdir(fxr))):
        return False
    for v in (n for n in os.listdir(d) if n.startswith("10.")):
        try:
            with open(os.path.join(d, v, "Microsoft.NETCore.App.deps.json"), encoding="utf-8-sig") as f:
                deps = json.load(f)
        except Exception:
            continue
        names = {k.split("/")[-1] for t in deps.get("targets", {}).values() for lib in t.values()
                 for kind in ("runtime", "native") for k in lib.get(kind, {})}
        if names and all(os.path.isfile(os.path.join(d, v, n)) for n in names):
            return True
    return False


def net_runtime_dir(pfx):
    d = os.path.join(pfx, "drive_c", "Program Files", "dotnet", "shared", "Microsoft.NETCore.App")
    return os.path.join(d, sorted(n for n in os.listdir(d) if n.startswith("10."))[-1])


def group_lin(r):
    bash = git_bash()
    if not bash:
        r.check("bash to run install-linux.sh (Git Bash on Windows)", False)
        return
    if not os.path.isfile(TGZ):
        r.check("Linux tar built", False, TGZ + " is missing (python -I dev/build_zip.py)")
        return
    base = tempfile.mkdtemp(prefix="vcl-")

    home = os.path.join(base, "home")                       # never the real HOME: no real Steam can be found
    os.makedirs(home)

    def sh(script_dir, *args, stdin=b"", env=None, cwd=None):
        return run([bash, fwd(os.path.join(script_dir, "install-linux.sh")), *args], stdin,
                   dict(env or {}, HOME=fwd(home)), cwd)

    try:
        with tarfile.open(TGZ) as t:
            t.extractall(os.path.join(base, "pkg"), filter="data")
        pkg = os.path.join(base, "pkg", NAME)
        with zipfile.ZipFile(os.path.join(pkg, "bundled", "REFramework.zip")) as z:
            ours = z.read("dinput8.dll")
        net_dir = os.path.join(base, "net")                 # what the installer would download from Microsoft
        os.makedirs(net_dir)
        if not BUNDLE_DOTNET:
            shutil.copy(os.path.join(CACHE, NET_ZIP), net_dir)
        zd = ["--zip-dir", fwd(net_dir)]
        old, dev, other = ("reframework/autorun/coop8_old.lua", "reframework/autorun/coop8_dev.lua",
                           "reframework/autorun/other_mod.lua")

        lib1, g1, pfx1 = fake_library(base, "lib1")
        code, out = sh(pkg, *zd, env={"STEAM_ROOT": fwd(lib1)})
        r.check(f"fresh install, the game found in the Steam library: exit 0, 'Installing village-coop v{VERSION}'",
                code == 0 and f"Installing village-coop v{VERSION}" in out, tail(out))
        d = get(g1, "dinput8.dll")
        r.check(f"fresh install: REFramework's dinput8.dll, the mod's files, version file {VERSION}",
                d is not None and hashlib.sha256(d).hexdigest() == OUR_DINPUT and not mod_differs(pkg, g1)
                and get(g1, VERSION_FILE) == VERSION.encode(), mod_differs(pkg, g1))
        r.check("fresh install: .NET 10 put in the game's Proton prefix", prefix_net(pfx1), tail(out))
        cfg = config(g1)
        r.check("fresh install: Steam mode, no friend, no SteamID question; the launch option shown",
                cfg.get("mode") == "steam" and not cfg.get("peerSteamId") and "Friend's SteamID64" not in out
                and 'WINEDLLOVERRIDES="dinput8=n,b" %command%' in out, tail(out))
        r.check("fresh install: REFramework.NET's console window set to stay hidden", get(g1, NET_SETTINGS) == HIDDEN,
                get(g1, NET_SETTINGS))

        code, out = sh(pkg, "--game-dir", fwd(g1), *zd)
        r.check(f"the same version again: 'Reinstalling village-coop v{VERSION}', .NET already in the prefix",
                code == 0 and f"Reinstalling village-coop v{VERSION}" in out
                and "already in the game's Proton prefix" in out, tail(out))
        # (audit 2026-12-18, E16) an extraction cut short left a 10.x folder that counted as installed for good
        os.remove(os.path.join(net_runtime_dir(pfx1), "System.Private.CoreLib.dll"))
        code, out = sh(pkg, "--game-dir", fwd(g1), *zd)
        dn1 = os.path.join(pfx1, "drive_c", "Program Files", "dotnet")
        r.check("a .NET 10 in the prefix missing a file: put in again, whole, nothing left over",
                code == 0 and "incomplete" in out and prefix_net(pfx1)
                and not any(n.startswith(".village-coop") for n in os.listdir(dn1)), tail(out))

        lib2, g2, pfx2 = fake_library(base, "lib2", dinput=ours)
        make_older(g2, pkg, b'local VERSION = "0.3"')
        code, out = sh(pkg, "--game-dir", fwd(g2), *zd)
        r.check(f"update from v0.3: 'Updating village-coop v0.3 -> v{VERSION}', nothing asked, exit 0",
                code == 0 and f"Updating village-coop v0.3 -> v{VERSION}" in out, tail(out))
        r.check("update: the obsolete script and the dev tool removed, another mod's script kept",
                get(g2, old) is None and get(g2, dev) is None and get(g2, other) is not None
                and "Removed old reframework/autorun/coop8_old.lua" in out, tail(out))
        r.check(f"update: the friend's SteamID and the menu settings kept, the mod's files new, version file {VERSION}",
                config(g2).get("peerSteamId") == PEER and get(g2, "reframework/data/coop8_menu.json") == b'{"open_key": 120}'
                and not mod_differs(pkg, g2) and get(g2, VERSION_FILE) == VERSION.encode(), config(g2))
        r.check("update: the player's own REFramework.NET console setting kept", get(g2, NET_SETTINGS) == SHOWN,
                get(g2, NET_SETTINGS))

        lib3, g3, pfx3 = fake_library(base, "lib3", prefix=False)
        code, out = sh(pkg, "--game-dir", fwd(g3), *zd)
        r.check("no Proton prefix yet: the mod installed, says to start the game once and run this again",
                code == 0 and not mod_differs(pkg, g3) and "Start Resident Evil Village once" in out, tail(out))

        if BUNDLE_DOTNET:                                   # damage the bundled zip in a copy of the package
            script_dir = os.path.join(base, "bad")
            shutil.copytree(pkg, script_dir)
            zpath, extra = os.path.join(script_dir, "bundled", NET_ZIP), zd
        else:                                               # or the one "downloaded" (given with --zip-dir)
            script_dir, bad_net = pkg, os.path.join(base, "badnet")
            shutil.copytree(net_dir, bad_net)
            zpath, extra = os.path.join(bad_net, NET_ZIP), ["--zip-dir", fwd(bad_net)]
        with open(zpath, "r+b") as f:
            f.seek(os.path.getsize(zpath) // 2)
            b = f.read(1)
            f.seek(-1, 1)
            f.write(bytes([b[0] ^ 0xFF]))
        lib4, g4, pfx4 = fake_library(base, "lib4")
        code, out = sh(script_dir, "--game-dir", fwd(g4), *extra)
        r.check("a damaged .NET zip: 'damaged', exit 1, nothing changed in the game or the prefix",
                code == 1 and "damaged" in out and only_exe(g4) and not prefix_net(pfx4), tail(out))

        lib5, g5, _ = fake_library(base, "lib5", dinput=OTHER_DINPUT)
        code, out = sh(pkg, "--game-dir", fwd(g5), *zd, stdin=b"n\n")
        r.check("another mod's dinput8.dll, answer n: stops, nothing changed",
                code == 1 and "nothing was changed" in out and get(g5, "dinput8.dll") == OTHER_DINPUT
                and sorted(os.listdir(g5)) == ["dinput8.dll", "re8.exe"], tail(out))

        lib7, g7, _ = fake_library(base, "lib7", dinput=OTHER_DINPUT)
        code, out = sh(pkg, "--game-dir", fwd(g7), *zd)      # stdin closed: nobody answers
        r.check("another mod's dinput8.dll, nobody answers (stdin closed): stops, nothing changed",
                code == 1 and "nothing was changed" in out and get(g7, "dinput8.dll") == OTHER_DINPUT
                and sorted(os.listdir(g7)) == ["dinput8.dll", "re8.exe"], tail(out))

        part = os.path.join(base, "part")                   # a partly extracted archive: one script missing
        shutil.copytree(pkg, part)
        os.remove(os.path.join(part, "reframework", "autorun", "coop8_lobby.lua"))
        lib8, g8, _ = fake_library(base, "lib8")
        code, out = sh(part, "--game-dir", fwd(g8), *zd)
        r.check("a partly extracted archive (a script missing): extract it again, exit 1, nothing changed",
                code == 1 and "Extract the whole archive" in out and only_exe(g8), tail(out))
        part2 = os.path.join(base, "part2")                 # a bundled file missing
        shutil.copytree(pkg, part2)
        os.remove(os.path.join(part2, "bundled", "csharp-api.zip"))
        lib12, g12, _ = fake_library(base, "lib12")
        code, out = sh(part2, "--game-dir", fwd(g12), *zd)
        r.check("a bundled file missing: says so, exit 1, nothing changed, nothing downloaded",
                code == 1 and "bundled/csharp-api.zip is missing" in out and "Downloading" not in out
                and only_exe(g12), tail(out))

        planted = os.path.join(base, "planted")              # run from a folder holding a json.py
        os.makedirs(planted)
        put(planted, "json.py", b'raise SystemExit("a json.py in the current folder was imported")\n')
        lib9, g9, _ = fake_library(base, "lib9")
        code, out = sh(pkg, "--game-dir", fwd(g9), *zd, cwd=planted)
        r.check("run from a folder with a json.py: the helper doesn't import it",
                code == 0 and "was imported" not in out and not mod_differs(pkg, g9), tail(out))

        for name, args, answer in (("lib10", ["--yes"], b""), ("lib11", [], b"y\n")):
            _, gy, _ = fake_library(base, name, dinput=OTHER_DINPUT)
            code, out = sh(pkg, "--game-dir", fwd(gy), *zd, *args, stdin=answer)
            d = get(gy, "dinput8.dll")
            r.check(f"another mod's dinput8.dll, {'--yes' if args else 'answer y'}: replaced, the old one kept as dinput8.dll.backup",
                    code == 0 and d is not None and hashlib.sha256(d).hexdigest() == OUR_DINPUT
                    and get(gy, "dinput8.dll.backup") == OTHER_DINPUT, tail(out))
            if not args:                                    # (audit 2026-12-18, E18) a second other dinput8.dll later
                put(gy, "dinput8.dll", OTHER_DINPUT + b" 2")
                code, out = sh(pkg, "--game-dir", fwd(gy), *zd, stdin=b"y\n")
                r.check("a second other dinput8.dll, answer y: the first backup kept, the new one as dinput8.dll.backup2",
                        code == 0 and get(gy, "dinput8.dll.backup") == OTHER_DINPUT
                        and get(gy, "dinput8.dll.backup2") == OTHER_DINPUT + b" 2" and "dinput8.dll.backup2" in out,
                        tail(out))
                code, out = sh(pkg, "--game-dir", fwd(gy), "--uninstall")
                r.check("uninstall with backups: they are left and named",
                        code == 0 and get(gy, "dinput8.dll.backup") == OTHER_DINPUT and "dinput8.dll.backup2" in out
                        and "dinput8.dll.backup," in out, tail(out))

        pold = with_old(pkg, os.path.join(base, "pold"))
        _, go, _ = fake_library(base, "lib13", dinput=OLD_DINPUT)
        code, out = sh(pold, "--game-dir", fwd(go), *zd)     # stdin closed: a question would stop it
        d = get(go, "dinput8.dll")
        r.check("updating from v0.5.19: its REFramework replaced by the new one, no question, no backup",
                code == 0 and d is not None and hashlib.sha256(d).hexdigest() == OUR_DINPUT and "another mod" not in out
                and get(go, "dinput8.dll.backup") is None and not mod_differs(pkg, go), tail(out))
        _, gu, _ = fake_library(base, "lib14", dinput=OLD_DINPUT)
        code, out = sh(pold, "--game-dir", fwd(gu), "--uninstall")
        r.check("uninstall with v0.5.19's REFramework still there: removed", code == 0 and get(gu, "dinput8.dll") is None, tail(out))

        lone = os.path.join(base, "lone")
        os.makedirs(lone)
        shutil.copy(os.path.join(pkg, "install-linux.sh"), lone)
        lib6, g6, _ = fake_library(base, "lib6")
        code, out = sh(lone, "--game-dir", fwd(g6), *zd)
        r.check("the script alone (not extracted with the rest): 'Extract the whole archive' first, exit 1",
                code == 1 and "Extract the whole archive" in out and only_exe(g6), tail(out))
        code, out = sh(pkg, "--game-dir", fwd(g6), *zd, "--friend-id", "12345")
        r.check("--friend-id that isn't a SteamID64: exit 1, nothing changed", code == 1 and only_exe(g6), tail(out))
        code, out = sh(pkg, "--game-dir", fwd(g6), *zd, "--friend-id", PEER)
        r.check("--friend-id <SteamID64>: saved as the friend", code == 0 and config(g6).get("peerSteamId") == PEER, tail(out))

        put(g1, old, b"-- left by an older version\n")
        put(g1, other, b"-- someone else's script\n")
        code, out = sh(pkg, "--game-dir", fwd(g1), "--uninstall")
        left = [f for f in OURS + [VERSION_FILE, "dinput8.dll", old] if get(g1, f) is not None]
        r.check("uninstall: the mod's files, old coop8 scripts, the version file and dinput8.dll removed",
                code == 0 and not left, left or tail(out))
        r.check("uninstall: the settings, another mod's script and the prefix's .NET left",
                get(g1, CONFIG) is not None and get(g1, other) is not None and prefix_net(pfx1))
    finally:
        shutil.rmtree(base, ignore_errors=True)


GROUPS = {"pkg": group_pkg, "win": group_win, "lin": group_lin}


def main(argv):
    names = argv or list(GROUPS)
    failed = 0
    for name in names:
        r = Report(name)
        print(f"== {name}", flush=True)
        GROUPS[name](r)
        print(f"{name} {sum(r.rows)}/{len(r.rows)}", flush=True)
        failed += len(r.rows) - sum(r.rows)
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
