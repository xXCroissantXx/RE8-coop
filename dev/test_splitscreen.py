"""test_splitscreen.py (dev, 2026-12-26): split screen's helper (split-screen.ps1): its file work, its rules and its running beside player 1's
game, against a made-up Steam library and saves in a temp folder. No game, no Steam: stand-ins with small windows.
    python -I dev/test_splitscreen.py [files] [half] [readonly] [saves] [accounts] [check] [remove] [rects] [names] [games] [quick] [trouble] [broken] [ends]
(without a name: all of them, side by side)"""
import ctypes, hashlib, json, os, re, shutil, stat, subprocess, sys, tempfile, time
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PS1 = os.path.join(ROOT, "split-screen.ps1")
GAME = "Resident Evil Village BIOHAZARD VILLAGE"
BIG = ["re8.exe", "re_chunk_000.pak", "re_chunk_000.pak.patch_001.pak", "steam_api64.dll", "dinput8.dll", "dlc/re_dlc_stm_1.pak"]
OWN = ["config.ini", "config_default.ini", "shader.cache", "ref_dropdown_status.ini", "re2_fw_config.txt", "someone_elses.json", "reframework/autorun/coop8_menu.lua", "reframework/plugins/source/CoopNet.cs", "reframework/data/coop8/view_fps.png"]
CONFIG = "[AppRenderConfig]\r\nHDRMode=true\r\nFPS=FPS60\r\n[RenderConfig]\r\nWindowMode=FullScreen\r\nVSync=true\r\nBrightness=5\r\n"
rows = []


def check(name, ok, info=""):
    rows.append(bool(ok))
    print(("PASS " if ok else "FAIL ") + name + (": " + str(info)[:400] if info != "" and not ok else ""), flush=True)


def put(p, text):
    os.makedirs(os.path.dirname(p), exist_ok=True)
    with open(p, "wb") as f:
        f.write(text if isinstance(text, bytes) else text.encode())


def get(p):
    with open(p, "rb") as f:
        return f.read()


LIVE = ("reframework/data/coop8_split_want.txt", "reframework/data/coop8_split_helper.txt")      # (the two notes player 1's game and the helper pass each other)


def tree(d):
    return {os.path.relpath(os.path.join(dp, f), d).replace("\\", "/"): hashlib.sha256(get(os.path.join(dp, f))).hexdigest() for dp, _, fs in os.walk(d) for f in fs
            if os.path.relpath(os.path.join(dp, f), d).replace("\\", "/") not in LIVE}


class World:
    def __init__(s, base):
        s.base = base
        s.common = os.path.join(base, "steamapps", "common")
        s.game = os.path.join(s.common, GAME)
        s.remote = os.path.join(base, "remote")
        for f in BIG:
            put(os.path.join(s.game, f), "big " + f)
        put(os.path.join(s.game, "config.ini"), CONFIG)
        for f in ("shader.cache", "config_default.ini", "ref_dropdown_status.ini", "re2_fw_config.txt", "someone_elses.json"): put(os.path.join(s.game, f), "small " + f)
        put(os.path.join(s.game, "re2_framework_log.txt"), "a log"); put(os.path.join(s.game, "reframework_crash.dmp"), "a dump")
        put(os.path.join(s.game, "reframework/autorun/coop8_menu.lua"), 'local VERSION = "0.8.0"')
        put(os.path.join(s.game, "reframework/autorun/coop8_split.lua"), "-- split")
        put(os.path.join(s.game, "reframework/plugins/source/CoopNet.cs"), "// net")
        put(os.path.join(s.game, "reframework/data/coop8/view_fps.png"), "png"); put(os.path.join(s.game, "reframework/village-coop/split-screen.ps1"), "the helper itself")
        put(os.path.join(s.game, "reframework/data/coop8_menu.json"), '{"look":"chris"}')
        put(os.path.join(s.game, "reframework/data/coop8_kit.txt"), "kit"); put(os.path.join(s.game, "reframework/data/coop8_coopsaves.txt"), "coop saves")
        put(os.path.join(s.game, "reframework/data/coopnet_config.json"), '{"mode":"steam","peerSteamId":"76561198000000002"}')
        put(os.path.join(s.game, "reframework/data/save_backups/1/data00-1.bin"), "backup")
        for f in ("data00-1.bin", "data000.bin", "data001Slot.bin", "data003Slot.bin"):
            put(os.path.join(s.remote, "win64_save", f), "save " + f)
        s.before = (tree(s.game), tree(os.path.join(s.remote, "win64_save")))

    def copy(s, n):
        return os.path.join(s.common, f"{GAME} - split screen player {n}")

    def do(s, *what, **o):
        # (into a file: a pipe would stay open as long as a game the launcher started)
        with tempfile.TemporaryFile("w+", encoding="utf-8", errors="replace") as f:
            r = subprocess.run(["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", PS1, "-Do", *what, "-GameDir", s.game, "-TestRemote", o.get("remote", s.remote),
                                "-TestFacts", o.get("facts", "steam=1;user=1;links=1")], stdout=f, stderr=subprocess.STDOUT, stdin=subprocess.DEVNULL, timeout=100)
            f.seek(0)
            return r.returncode, f.read().strip()

    def locked(s, path):
        """nobody else can open this file until the answer is called (as a virus scanner or Steam holds one)"""
        k = ctypes.WinDLL("kernel32", use_last_error=True); k.CreateFileW.restype = ctypes.c_void_p
        h = k.CreateFileW(ctypes.c_wchar_p(path), 0x80000000, 0, None, 3, 0, None)
        assert h != ctypes.c_void_p(-1).value
        return lambda: k.CloseHandle(ctypes.c_void_p(h))

    def untouched(s, after):
        check(f"after {after}: the game folder and the normal saves are as they were", (tree(s.game), tree(os.path.join(s.remote, "win64_save"))) == s.before)


def files(w):
    code, out = w.do("prepare")
    check("prepare", code == 0, out)
    check("no copy for player 1", not os.path.exists(w.copy(1)))
    for n in (2,):
        c = w.copy(n)
        check(f"copy {n}: the helper isn't in it", not os.path.exists(os.path.join(c, "reframework/village-coop")))
        check(f"copy {n}: the big files are the same file on the disk", all(os.path.exists(os.path.join(c, f)) and os.path.samefile(os.path.join(c, f), os.path.join(w.game, f)) for f in BIG),
              [f for f in BIG if not os.path.exists(os.path.join(c, f))])
        check(f"copy {n}: what the game writes to is its own", all(os.path.exists(os.path.join(c, f)) and not os.path.samefile(os.path.join(c, f), os.path.join(w.game, f)) for f in OWN))
        check(f"copy {n}: both markers", get(os.path.join(c, "village-coop-split-copy.txt")).strip() == get(os.path.join(c, "reframework/data/coop8_split_copy.txt")).strip() == b"player=%d" % n)
        check(f"copy {n}: Steam's app id", get(os.path.join(c, "steam_appid.txt")).strip() == b"1196590")
        cfg = json.loads(get(os.path.join(c, "reframework/data/coopnet_config.json")))
        check(f"copy {n}: the local link", cfg["mode"] == "local" and cfg["localPlayer"] == n and "7656" not in json.dumps(cfg), cfg)
        ini = get(os.path.join(c, "config.ini")).decode()
        check(f"copy {n}: windowed, no HDR, the rest kept", all(x in ini for x in ("WindowMode=Normal\r\n", "VSync=false\r\n", "HDRMode=false\r\n", "Brightness=5", "FPS=FPS60")) and "FullScreen" not in ini, ini)
        check(f"copy {n}: no logs, dumps or save backups", not any(os.path.exists(os.path.join(c, f)) for f in ("re2_framework_log.txt", "reframework_crash.dmp", "reframework/data/save_backups")))
        check(f"copy {n}: the player's settings", get(os.path.join(c, "reframework/data/coop8_menu.json")) == b'{"look":"chris"}')
    w.untouched("the first start")
    # the game and the mod updated; the copies' own things changed by play
    c = w.copy(2)
    put(os.path.join(c, "config.ini"), get(os.path.join(c, "config.ini")).decode().replace("Brightness=5", "Brightness=9").replace("WindowMode=Normal", "WindowMode=Borderless"))
    put(os.path.join(c, "reframework/data/coop8_kit.txt"), "kit after play")
    put(os.path.join(c, "reframework/data/coop8_menu.json"), '{"look":"rose"}')
    put(os.path.join(w.game, "reframework/autorun/coop8_menu.lua"), 'local VERSION = "0.8.1"')
    os.remove(os.path.join(w.game, "reframework/autorun/coop8_split.lua")); put(os.path.join(w.game, "reframework/autorun/coop8_new.lua"), "-- new")
    os.remove(os.path.join(w.game, "re_chunk_000.pak")); put(os.path.join(w.game, "re_chunk_000.pak"), "a new pak")      # (Steam puts a new file there)
    os.remove(os.path.join(w.game, "re_chunk_000.pak.patch_001.pak"))
    put(os.path.join(w.game, "natives/stm/x.tex"), "another mod's file")
    w.before = (tree(w.game), w.before[1])
    code, out = w.do("prepare")
    check("prepare again", code == 0, out)
    ini = get(os.path.join(c, "config.ini")).decode()
    check("again: the copy's own settings kept, still windowed", "Brightness=9" in ini and "WindowMode=Normal" in ini, ini)
    check("again: its notes kept", get(os.path.join(c, "reframework/data/coop8_kit.txt")) == b"kit after play" and get(os.path.join(c, "reframework/data/coop8_menu.json")) == b'{"look":"rose"}')
    check("again: the new mod script", get(os.path.join(c, "reframework/autorun/coop8_menu.lua")).endswith(b'"0.8.1"') and os.path.exists(os.path.join(c, "reframework/autorun/coop8_new.lua")))
    check("again: a script that is gone is gone here", not os.path.exists(os.path.join(c, "reframework/autorun/coop8_split.lua")))
    check("again: the new pak", os.path.samefile(os.path.join(c, "re_chunk_000.pak"), os.path.join(w.game, "re_chunk_000.pak")))
    check("again: a pak that is gone is gone here", not os.path.exists(os.path.join(c, "re_chunk_000.pak.patch_001.pak")))
    check("again: other mods' files too", os.path.exists(os.path.join(c, "natives/stm/x.tex")))
    w.untouched("the second start")
    # a folder with a copy's name that isn't ours
    shutil.rmtree(w.copy(2)); put(os.path.join(w.copy(2), "holiday.jpg"), "mine")
    code, out = w.do("prepare")
    check("a folder that isn't ours is refused, said", code != 0 and "player 2" in out, out)
    check("and not touched", tree(w.copy(2)) == {"holiday.jpg": hashlib.sha256(b"mine").hexdigest()})


def half(w):
    """the first copying breaks off (the PC goes off, a file is held by another program)"""
    free = w.locked(os.path.join(w.game, "reframework", "plugins", "source", "CoopNet.cs"))
    code, out = w.do("prepare")
    check("broken off: said", code != 0, out)
    check("broken off: no game in the half-made copy that could be opened", not os.path.exists(os.path.join(w.copy(2), "re8.exe")))
    free(); code, out = w.do("prepare")
    check("the next start finishes it", code == 0 and os.path.exists(os.path.join(w.copy(2), "re8.exe")), out)
    os.remove(os.path.join(w.copy(2), "reframework", "autorun", "coop8_menu.lua")); free = w.locked(os.path.join(w.copy(2), "dlc", "re_dlc_stm_1.pak"))
    w.do("remove")
    check("taking it away breaks off: the game went first", not os.path.exists(os.path.join(w.copy(2), "re8.exe")))
    free(); w.untouched("copying that broke off")


def readonly(w):
    """files the player made read-only (a common tip to keep graphics settings), and settings of other mods in folders of their own"""
    put(os.path.join(w.game, "someones_mod", "settings.ini"), "a=1"); w.before = (tree(w.game), w.before[1])
    ro = [os.path.join(w.game, f) for f in ("config.ini", "re2_fw_config.txt", "re8.exe")] + [os.path.join(w.remote, "win64_save", "data00-1.bin")]
    for f in ro: os.chmod(f, stat.S_IREAD)
    for i in (1, 2):
        code, out = w.do("prepare"); check(f"read-only settings: start {i}", code == 0, out)
    code, out = w.do("saves"); check("a read-only save", code == 0, out)
    can = lambda f: bool(os.stat(f).st_mode & stat.S_IWRITE)
    check("the copies' own can be written", all(can(os.path.join(w.copy(2), f)) for f in ("config.ini", "re2_fw_config.txt")) and can(os.path.join(w.remote, "win64_save_split2", "data00-1.bin")))
    a, b = os.path.join(w.copy(2), "someones_mod", "settings.ini"), os.path.join(w.game, "someones_mod", "settings.ini")
    check("settings in a folder are the copy's own too", os.path.exists(a) and not os.path.samefile(a, b))
    code, out = w.do("remove"); check("remove with read-only files", code == 0, out)
    check("the player's own files stay read-only", not any(can(f) for f in ro), [f for f in ro if can(f)])
    for f in ro: os.chmod(f, stat.S_IREAD | stat.S_IWRITE)
    w.untouched("read-only files")


def accounts(w):
    """two Steam accounts on one PC: each player 2 has their own saves, and the notes that belong to them"""
    other = os.path.join(w.base, "remote2"); put(os.path.join(other, "win64_save", "data00-1.bin"), "other system")
    A, B = dict(facts="steam=1;user=11;links=1"), dict(facts="steam=1;user=22;links=1", remote=other)
    kit = os.path.join(w.copy(2), "reframework/data/coop8_kit.txt")
    w.do("prepare"); w.do("saves", **A)
    put(kit, "A's player 2")
    code, out = w.do("saves", **B)
    check("another account: starts with no notes", code == 0 and not os.path.exists(kit), out)
    put(kit, "B's player 2")
    code, out = w.do("saves", **A)
    check("the first one again: its notes are back", code == 0 and get(kit) == b"A's player 2", out)
    code, out = w.do("saves", **B)
    check("and the other's", code == 0 and get(kit) == b"B's player 2", out)
    for v, want in (("5", "5"), ("-2147483000", "2147484296"), ("0", "0")):      # (Windows' registry gives a number above 2^31 as a negative one)
        code, out = w.do("user", "-Name", v); check(f"Steam's account number {v}", out == want, out)
    w.untouched("two accounts")


def saves(w):
    w.do("prepare")
    code, out = w.do("saves")
    s = lambda n: tree(os.path.join(w.remote, f"win64_save_split{n}"))
    check("saves", code == 0, out)
    check("player 2 gets the system file only", s(2) == {"data00-1.bin": w.before[1]["data00-1.bin"]}, s(2))
    check("player 1's saves aren't copied anywhere", not os.path.exists(os.path.join(w.remote, "win64_save_split1")))
    d = os.path.join(w.copy(2), "reframework/data")
    check("nor player 1's notes about them", not any(os.path.exists(os.path.join(d, f)) for f in ("coop8_kit.txt", "coop8_coopsaves.txt")))
    told = os.path.join(w.copy(2), "village-coop-split-steam.txt")
    check("Steam is to hear of it", os.path.exists(told) and get(told).decode().split() == ["+win64_save_split2/data00-1.bin"])
    put(os.path.join(w.remote, "win64_save_split2", "data00-1.bin"), "player 2's own by now"); put(os.path.join(w.remote, "win64_save_split2", "data004Slot.bin"), "player 2's")
    a = s(2); os.remove(told)
    code, out = w.do("saves")
    check("a second start changes no save", code == 0 and s(2) == a and not os.path.exists(told), out)
    # copying that breaks off isn't taken for done
    shutil.rmtree(os.path.join(w.remote, "win64_save_split2"))
    free = w.locked(os.path.join(w.remote, "win64_save", "data00-1.bin")); code, out = w.do("saves"); free()
    check("the system file held by another program: said", code != 0, out)
    code, out = w.do("saves")
    check("and the next start copies it", code == 0 and s(2) == {"data00-1.bin": w.before[1]["data00-1.bin"]} and os.path.exists(told), (out, s(2)))
    w.untouched("player 2's first save")
    os.remove(os.path.join(w.remote, "win64_save", "data00-1.bin")); shutil.rmtree(os.path.join(w.remote, "win64_save_split2"))
    code, out = w.do("saves"); check("player 1 has no system file yet: player 2 begins without one", code == 0 and s(2) == {}, (out, s(2)))


def checks(w):
    ok = "steam=1;user=1;links=1"
    for name, facts, inputs, words in (
            ("all well", ok, "keyboard,pad", None), ("two controllers", ok, "pad,pad", None),
            ("Steam isn't running", ok.replace("steam=1", "steam=0"), "keyboard,pad", "Steam"), ("nobody signed in", ok.replace("user=1", "user=0"), "keyboard,pad", "signed in"),
            ("no hard links", ok.replace("links=1", "links=0"), "keyboard,pad", "NTFS"), ("both on the keyboard", ok, "keyboard,keyboard", "keyboard")):
        code, out = w.do("check", "-Inputs", inputs, facts=facts)
        check("check: " + name, (code == 0) if words is None else (code != 0 and words in out and len(out) < 200), (code, out))
        check("check: " + name + ": no words of the old launcher", "press Start" not in out and ".cmd" not in out, out)
    w.untouched("the checks")


def remove(w):
    w.do("prepare"); w.do("saves")
    put(os.path.join(w.copy(2), "reframework/data/coop8_kit.txt"), "kit after play")
    a = tree(os.path.join(w.remote, "win64_save_split2"))
    code, out = w.do("remove")
    left = set(tree(w.copy(2)))
    check("remove: only the notes and markers stay", code == 0 and "village-coop-split-copy.txt" in left and "reframework/data/coop8_kit.txt" in left
          and all(f == "village-coop-split-copy.txt" or f.startswith("reframework/data/") for f in left), (out, left))
    check("remove: player 2's saves stay, said where", tree(os.path.join(w.remote, "win64_save_split2")) == a and "win64_save_split2" in out, out)
    w.untouched("remove")
    code, out = w.do("prepare")
    check("installed again: the notes are picked up", code == 0 and get(os.path.join(w.copy(2), "reframework/data/coop8_kit.txt")) == b"kit after play" and os.path.exists(os.path.join(w.copy(2), "re8.exe")), out)
    shutil.rmtree(w.copy(2)); put(os.path.join(w.copy(2), "holiday.jpg"), "mine")
    code, out = w.do("remove")
    check("remove: a folder that isn't ours stays, nothing said", code == 0 and out == "" and tree(w.copy(2)) == {"holiday.jpg": hashlib.sha256(b"mine").hexdigest()}, out)


def rects(w):
    for layout, b, want in (("stacked", "0,0,2560,1440", "0,0,2560,720 0,720,2560,720"), ("side", "0,0,2560,1440", "0,0,1280,1440 1280,0,1280,1440"),
                            ("stacked", "0,0,1920,1081", "0,0,1920,540 0,540,1920,541"), ("side", "-1921,0,1921,1080", "-1921,0,960,1080 -961,0,961,1080"),
                            ("monitors", "0,0,2560,1440;2560,0,1920,1080", "0,0,2560,1440 2560,0,1920,1080")):
        code, out = w.do("rects", "-Layout", layout, "-Bounds", b)
        check(f"{layout} on {b}", code == 0 and out == want, out)


def names(w):
    for n, want in (("win64_save_split2/data00-1.bin", 1), ("win64_save_split2/data003Slot.bin", 1), ("win64_save_split1/data000.bin", 0), ("win64_save/data00-1.bin", 0), ("win64_save_split3/data000.bin", 0),
                    ("win64_save_split2/../win64_save/data000.bin", 0), ("win64_save_split2/data000.bin.exe", 0), ("win64_save_split2/data000.bin\nx", 0), ("", 0)):
        code, out = w.do("name", "-Name", n)
        check(f"Steam gets {n!r}: {bool(want)}", out == str(bool(want)), out)


FAKE = r"""
using System; using System.IO; using System.Windows.Forms;
static class Fake {
    // stands in for the game: a window, and the split script's status file. fake.txt beside it: "silent" (never says ready), "slow" (REFramework's first start: its log, ready after 6 s), "stuck" (its log only, once), "nosplit" (its log goes on, with other scripts' lines), "stubborn" (won't close), "die" (goes by itself)
    [STAThread] static void Main() {
        if (System.Diagnostics.Process.GetCurrentProcess().ProcessName == "CrashReport") { var c = new Form { Text = "Crash Report Tool", StartPosition = FormStartPosition.Manual, Left = 70, Top = 70, Width = 100, Height = 80, ShowInTaskbar = false }; var q = new Timer { Interval = 15000 }; q.Tick += (o, e) => Environment.Exit(0); c.Shown += (o, e) => q.Start(); Application.Run(c); return; }
        string dir = AppDomain.CurrentDomain.BaseDirectory, data = Path.Combine(dir, "reframework\\data"), how = !File.Exists(dir + "village-coop-split-copy.txt") ? "one" : File.Exists(dir + "fake.txt") ? File.ReadAllText(dir + "fake.txt").Trim() : "";
        if (how == "one") { var g = new Form { Text = "Resident Evil Village", StartPosition = FormStartPosition.Manual, Left = 60, Top = 60, Width = 320, Height = 240, ShowInTaskbar = false }; Application.Run(g); Environment.Exit(7); }
        File.AppendAllText(dir + "fake_out.txt", "started appid=" + Environment.GetEnvironmentVariable("SteamAppId") + " cwd=" + (Environment.CurrentDirectory.TrimEnd('\\') == dir.TrimEnd('\\')) + "\n");
        var f = new Form { Text = "Resident Evil Village", StartPosition = FormStartPosition.Manual, Left = 50, Top = 50, Width = 300, Height = 200, ShowInTaskbar = false };
        var t = new Timer { Interval = 300 }; int n = 0;
        if (how != "silent") File.WriteAllText(dir + "re2_framework_log.txt", "REFramework");
        t.Tick += (o, e) => { n++;
            if (how == "slow" || how == "nosplit") using (var l = new StreamWriter(new FileStream(dir + "re2_framework_log.txt", FileMode.Append, FileAccess.Write, FileShare.ReadWrite))) l.WriteLine(how == "slow" ? "Generating" : "[info] [coop8_menu] hello");
            if (how != "silent" && how != "stuck" && how != "nosplit" && how != "crash" && (how != "slow" || n > 20)) File.WriteAllText(Path.Combine(data, "coop8_split_status.txt"), File.ReadAllText(Path.Combine(data, "coop8_split_copy.txt")).Trim() + "\nready=1\nsave=ok\npad=none\ntime=" + DateTimeOffset.UtcNow.ToUnixTimeSeconds() + "\nend=1\n");
            if ((how == "crash" && n == 3) || (how == "latecrash" && n == 12)) System.Diagnostics.Process.Start(new System.Diagnostics.ProcessStartInfo(dir + "CrashReport.exe") { UseShellExecute = false, WorkingDirectory = dir });      // (the game stays, stopped, while its crash tool is open)
            if (how == "slow" && n == 18) using (var l = new StreamWriter(new FileStream(dir + "re2_framework_log.txt", FileMode.Append, FileAccess.Write, FileShare.ReadWrite))) l.WriteLine("[coop8_split] here");
            if (how == "die" && n > 8) Environment.Exit(0); };
        f.FormClosing += (o, e) => { File.AppendAllText(dir + "fake_out.txt", "asked to close\n"); if (how == "stubborn") e.Cancel = true; };
        f.Shown += (o, e) => t.Start(); Application.Run(f);
    }
}
"""


def fake_exe(w):
    os.remove(os.path.join(w.game, "re8.exe")); put(os.path.join(w.base, "fake.cs"), FAKE)
    subprocess.run(["powershell", "-NoProfile", "-Command", "Add-Type -Path '%s' -OutputAssembly '%s' -OutputType WindowsApplication -ReferencedAssemblies System.Windows.Forms,System.Drawing,System" %
                    (os.path.join(w.base, "fake.cs"), os.path.join(w.game, "re8.exe"))], check=True, capture_output=True)
    shutil.copy2(os.path.join(w.game, "re8.exe"), os.path.join(w.game, "CrashReport.exe"))
    w.before = (tree(w.game), w.before[1])


U = ctypes.windll.user32
U.GetForegroundWindow.restype = ctypes.c_void_p


def windows(pid):
    """a process's visible windows: (area, x, y, w, h, title, frame, noactivate)"""
    out = []

    @ctypes.WINFUNCTYPE(ctypes.c_bool, ctypes.c_void_p, ctypes.c_void_p)
    def cb(h, _):
        p, rc, t = ctypes.c_ulong(), (ctypes.c_long * 4)(), ctypes.create_unicode_buffer(200)
        U.GetWindowThreadProcessId(ctypes.c_void_p(h), ctypes.byref(p))
        if p.value == pid and U.IsWindowVisible(ctypes.c_void_p(h)):
            U.GetWindowRect(ctypes.c_void_p(h), rc); U.GetWindowTextW(ctypes.c_void_p(h), t, 200)
            a, b = rc[2] - rc[0], rc[3] - rc[1]
            out.append((a * b, rc[0], rc[1], a, b, t.value, bool(U.GetWindowLongW(ctypes.c_void_p(h), -16) & 0xC40000), bool(U.GetWindowLongW(ctypes.c_void_p(h), -20) & 0x08000000)))
        return True
    U.EnumWindows(cb, None)
    return sorted(out, reverse=True)


class Play:
    """player 1's stand-in game running, and the helper beside it, as the plugin starts it"""
    def __init__(s, w, facts="steam=1;user=1;links=1"):
        s.w, s.facts, s.id, s.helpers = w, facts, int(time.time() * 10), []
        s.monitor = os.path.join(w.base, "monitor.txt"); put(s.monitor, "0,0,401,300")
        s.one = subprocess.Popen([os.path.join(w.game, "re8.exe")], cwd=w.game)
        s.till(lambda: windows(s.one.pid), 10)
        time.sleep(2.0)                                         # (Windows moves a new window once, a second after it opened)
        s.serve()

    def serve(s):
        s.log = open(os.path.join(s.w.base, f"helper{len(s.helpers)}.txt"), "w+", encoding="utf-8")
        h = subprocess.Popen(["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", PS1, "-Do", "serve", "-GameDir", s.w.game, "-GamePid", str(s.one.pid), "-TestRemote", s.w.remote,
                              "-TestFacts", s.facts, "-Bounds", "@" + s.monitor], stdout=s.log, stderr=subprocess.STDOUT, stdin=subprocess.DEVNULL, creationflags=0x08000000)
        s.helpers.append(h)
        return h

    def path(s, name): return os.path.join(s.w.game, "reframework", "data", f"coop8_split_{name}.txt")

    def ask(s, want, new=True, half=1, inputs="keyboard,pad", layout="side", fps=60, light=0, show=0):
        s.id += new
        t = f"v=1\nwant={want}\nhalf={half}\nshow={show}\ninputs={inputs}\nlayout={layout}\nfps={fps}\nlight={light}\nid={s.id}\nend=1\n"
        for _ in range(50):
            try: put(s.path("want"), t); return s.id
            except OSError: time.sleep(0.02)

    def said(s):
        for _ in range(50):
            try:
                t = dict(l.split("=", 1) for l in get(s.path("helper")).decode().splitlines() if "=" in l)
                if t.get("end") == "1": return t
            except OSError: pass
            time.sleep(0.02)
        return {}

    def till(s, f, secs):
        t = time.time()
        while time.time() - t < secs:
            if f(): return True
            time.sleep(0.1)
        return False

    def phase(s, *names, secs=25):
        """waits until the helper answers this very request with one of these"""
        s.till(lambda: s.said().get("id") == str(s.id) and s.said().get("phase") in names, secs)
        t = s.said()
        return t if t.get("id") == str(s.id) and t.get("phase") in names else None

    def two(s):
        """player 2's stand-in games now running (their numbers)"""
        r = subprocess.run(["powershell", "-NoProfile", "-Command", "Get-Process re8 -ErrorAction SilentlyContinue | ForEach-Object { \"$($_.Id)|$($_.Path)\" }"], capture_output=True, text=True).stdout
        return [int(l.split("|")[0]) for l in r.splitlines() if l.strip().lower().endswith("|" + os.path.join(s.w.copy(2), "re8.exe").lower())]

    def out(s): s.log.seek(0); return s.log.read()[-600:]

    def close(s):
        s.one.poll() is None and s.one.kill()
        for h in s.helpers:
            try: h.wait(30)
            except subprocess.TimeoutExpired: h.kill()
        for p in s.two(): subprocess.run(["taskkill", "/F", "/PID", str(p)], capture_output=True)
        s.log.close()


def how(w, word): put(os.path.join(w.copy(2), "fake.txt"), word)


def games(w):
    """look, add, the places, remove. The windows are small and show for some seconds"""
    fake_exe(w); p = Play(w)
    try:
        first = windows(p.one.pid)[0]
        p.ask("look"); a = p.phase("idle")
        check("look: answers", a and a["monitors"].isdigit() and int(a["monitors"]) >= 1 and float(a["room"]) > 0, (a, p.out()))
        check("look: makes nothing", not os.path.exists(w.copy(2)) and not p.two()); check("look: player 1's window stays", windows(p.one.pid)[0] == first, (first, windows(p.one.pid)[0]))
        seen, moved = set(), []
        p.ask("two", half=0)
        def watch():
            t = p.said(); seen.add((t.get("phase"), t.get("msg")))
            for x in windows(p.helpers[0].pid): seen.add(("cover",) + x[1:5])
            f = ctypes.c_ulong(); U.GetWindowThreadProcessId(ctypes.c_void_p(U.GetForegroundWindow()), ctypes.byref(f)); f.value == p.helpers[0].pid and seen.add(("front", ""))
            if windows(p.one.pid)[0] != first: moved.append(1)
            return t.get("phase") in ("running", "failed")
        p.till(watch, 30); a = p.phase("running")
        check("two: running", a is not None, (p.said(), p.out()))
        check("on the way it says what it does", {x[0] for x in seen} >= {"copying", "starting"} and any("copy of the game" in (x[1] or "") for x in seen if x[0] == "copying"), seen)
        check("a dark window over player 2's half while it starts", ("cover", 200, 0, 201, 300) in seen, seen)
        check("it never takes the front", ("front", "") not in seen)
        check("not over it any more", p.till(lambda: not windows(p.helpers[0].pid), 3), windows(p.helpers[0].pid))
        check("player 1's window isn't touched while it's still full screen", not moved)
        two = p.two(); check("one game for player 2", len(two) == 1, two)
        x = windows(two[0])[0] if two else ()
        check("player 2's half, no frame, can't take the keyboard", x[1:5] == (200, 0, 201, 300) and x[6:] == (False, True), x)
        p.ask("two", new=False); p.till(lambda: windows(p.one.pid)[0][1:5] == (0, 0, 200, 300), 5); x = windows(p.one.pid)[0]
        check("player 1's half, no frame, once it's in a window", x[1:5] == (0, 0, 200, 300) and x[6:] == (False, False), x)
        t = dict(l.split("=", 1) for l in get(os.path.join(w.copy(2), "reframework/data/coop8_split.txt")).decode().split())
        check("player 2's settings", (t["v"], t["player"], t["players"], t["inputs"], t["fps"], t["light"], t["sound"], t["end"]) == ("1", "2", "2", "keyboard,pad", "60", "0", "p1", "1") and int(t["time"]) > 1.7e9, t)
        check("the system file is player 2's", os.listdir(os.path.join(w.remote, "win64_save_split2")) == ["data00-1.bin"]); check("no copy for player 1", not os.path.exists(w.copy(1)))
        p.ask("one", half=0); a = p.phase("idle")
        check("one: player 2's game is asked to close", a is not None and not p.two() and "asked to close" in get(os.path.join(w.copy(2), "fake_out.txt")).decode(), (p.said(), p.out()))
        o = get(os.path.join(w.copy(2), "fake_out.txt")).decode(); check("Steam's id and its own folder", o.startswith("started appid=1196590 cwd=True\n"), o)
        check("player 1's game goes on", p.one.poll() is None); w.untouched("adding and removing")
        # again, with the other choices
        p.ask("two", inputs="pad,keyboard", layout="stacked", fps=90, light=1); a = p.phase("running"); two = p.two()
        check("again: beside the same player 1", a is not None and len(two) == 1 and windows(two[0])[0][1:5] == (0, 150, 401, 150), (p.said(), two and windows(two[0])))
        check("the keyboard's player can be clicked, the other can't take it", windows(two[0])[0][7] is False and p.till(lambda: windows(p.one.pid)[0][7], 3))
        t = dict(l.split("=", 1) for l in get(os.path.join(w.copy(2), "reframework/data/coop8_split.txt")).decode().split()); check("with its settings", (t["inputs"], t["fps"], t["light"]) == ("pad,keyboard", "90", "1"), t)
        # (full screen at another size than the desktop's: the monitor has that size until player 1's game is in a window; 2026-12-27)
        put(p.monitor, "0,0,500,360"); p.till(lambda: windows(p.one.pid)[0][1:5] == (0, 0, 500, 180) and windows(two[0])[0][1:5] == (0, 180, 500, 180), 4)
        check("the monitor changes size: one half each of the new one", (windows(p.one.pid)[0][1:5], windows(two[0])[0][1:5]) == ((0, 0, 500, 180), (0, 180, 500, 180)), (windows(p.one.pid)[0], windows(two[0])[0]))
        p.ask("two", new=False, inputs="pad,keyboard", layout="stacked", fps=90, light=1, show=1); p.till(lambda: windows(p.one.pid)[0][1:5] == (0, 0, 500, 360), 4)
        check("  and all of it for one game", windows(p.one.pid)[0][1:5] == (0, 0, 500, 360), windows(p.one.pid)[0])
        p.ask("one", half=0); p.phase("idle"); check("player 1's window can take the keyboard again", p.till(lambda: not windows(p.one.pid)[0][7], 3))
    finally: p.close()
    w.untouched("all that")


def handles(pid):
    out = []

    @ctypes.WINFUNCTYPE(ctypes.c_bool, ctypes.c_void_p, ctypes.c_void_p)
    def cb(h, _):
        p = ctypes.c_ulong(); U.GetWindowThreadProcessId(ctypes.c_void_p(h), ctypes.byref(p))
        out.append((p.value, bool(U.IsWindowVisible(ctypes.c_void_p(h))))); return True
    U.EnumWindows(cb, None)      # (from the top down)
    return [i for i, x in enumerate(out) if x == (pid, True)]


def screen(w):
    """menus, loading and cutscenes on the whole screen, split only while both play (show: 0 split, 1 or 2 that game)"""
    fake_exe(w); w.do("prepare"); p = Play(w)
    try:
        covers = set(); p.ask("two", show=1)
        p.till(lambda: [covers.add(x[1:5]) for x in windows(p.helpers[0].pid)] and False or p.said().get("id") == str(p.id) and p.said().get("phase") in ("running", "failed"), 30)
        two = p.two(); check("running, player 1's game whole", p.phase("running") is not None and p.till(lambda: windows(p.one.pid)[0][1:5] == (0, 0, 401, 300), 3), (p.said(), windows(p.one.pid)[0], p.out()))
        check("no dark window meanwhile", not covers, covers); one, two = p.one.pid, two[0]
        def under(top, low, name): check(name, p.till(lambda: handles(top)[0] < handles(low)[0], 3), (handles(top), handles(low)))
        under(one, two, "player 2's is under it"); check("ready in its half", p.till(lambda: windows(two)[0][1:5] == (200, 0, 201, 300), 3), windows(two)[0])
        def go(show):
            p.ask("two", new=False, show=show); t = time.time()
            want = {0: ((0, 0, 200, 300), (200, 0, 201, 300)), 1: ((0, 0, 401, 300), None), 2: (None, (0, 0, 401, 300))}[show]
            good = p.till(lambda: all(b is None or windows(a)[0][1:5] == b for a, b in zip((one, two), want)), 3); return good, round(time.time() - t, 2)
        a = go(0); check("split: one half each, at once", a[0] and a[1] < 0.6, (a, windows(one)[0], windows(two)[0]))
        a = go(2); check("player 2's whole", a[0] and a[1] < 0.6, (a, windows(two)[0])); under(two, one, "player 1's is under it")
        a = go(1); check("player 1's whole", a[0] and a[1] < 0.6, (a, windows(one)[0])); under(one, two, "player 2's is under it again")
        a = go(0); check("and split again", a[0], (a, windows(one)[0], windows(two)[0])); check("still the same games", p.two() == [two] and p.one.poll() is None)
        p.ask("one", half=0); check("off", p.phase("idle") is not None)
    finally: p.close()
    w.untouched("the whole screen")


def quick(w):
    """changing one's mind, and a second helper"""
    fake_exe(w); p = Play(w)
    try:
        for k in range(700): put(os.path.join(w.game, f"natives/stm/{k // 50}/{k}.tex"), "x" * 50)
        w.before = (tree(w.game), w.before[1])
        p.ask("two"); check("copying", p.phase("copying") is not None, (p.said(), p.out()))
        p.ask("one", half=0); a = p.phase("idle", secs=15)
        check("one while copying: no game is started", a is not None and not p.two() and not os.path.exists(os.path.join(w.copy(2), "fake_out.txt")), (p.said(), p.out()))
        check("and no dark window is left", not windows(p.helpers[0].pid))
        for k in range(3): p.ask("two"); time.sleep(0.15); p.ask("one", half=0); time.sleep(0.15)
        p.ask("two"); a = p.phase("running", secs=30); check("on and off quickly: the last word counts", a is not None and len(p.two()) == 1, (p.said(), p.two(), p.out()))
        p.ask("one", half=0); p.ask("two"); a = p.phase("running", secs=30); check("off and on at once: one game", a is not None and len(p.two()) == 1, (p.said(), p.two()))
        h = p.serve(); check("a second helper for the same game ends at once", p.till(lambda: h.poll() is not None, 12) and p.helpers[0].poll() is None); check("and nothing else changed", len(p.two()) == 1)
    finally: p.close()
    w.untouched("quick changes")


def trouble(w):
    fake_exe(w); w.do("prepare")
    for name, facts, words in (("no NTFS", "steam=1;user=1;links=0", "NTFS"), ("Steam not signed in", "steam=1;user=0;links=1", "signed in")):
        p = Play(w, facts)
        try:
            p.ask("two"); a = p.phase("failed"); check(name + ": failed, said", a and words in a["msg"] and "press Start" not in a["msg"] and ".cmd" not in a["msg"] and not p.two() and not windows(p.helpers[0].pid), (p.said(), p.out()))
        finally: p.close()
    how(w, "silent"); p = Play(w, "steam=1;user=1;links=1;wait=4")
    try:
        p.ask("two"); a = p.phase("failed", secs=30)
        check("a game that never says its saves are its own is closed, said", a and "village-coop didn't start" in a["msg"] and not p.two(), (p.said(), p.out()))
        how(w, ""); p.ask("two"); check("and it can be tried again", p.phase("running") is not None, p.said())
    finally: p.close()
    shutil.rmtree(w.copy(2)); put(os.path.join(w.copy(2), "holiday.jpg"), "mine"); p = Play(w)
    try:
        p.ask("two"); a = p.phase("failed"); check("a folder in the way: failed, said", a and "isn't village-coop's" in a["msg"] and "press Start" not in a["msg"], (p.said(), p.out()))
        check("and not touched", tree(w.copy(2)) == {"holiday.jpg": hashlib.sha256(b"mine").hexdigest()})
    finally: p.close()
    w.untouched("trouble")


def broken(w):
    """REFramework is there, the mod isn't: an ordinary game on the normal saves must not stay open"""
    fake_exe(w); w.do("prepare")
    for word, facts, name, ends in (("stuck", "wait=3;quiet=4;ready=60", "REFramework stopped before the mod", "failed"), ("nosplit", "wait=4;quiet=30;ready=60", "the mod's other scripts run, this one doesn't", "failed"),
                                    ("slow", "wait=3;quiet=3;ready=30", "a slow first start is waited for", "running")):
        how(w, word); p = Play(w, "steam=1;user=1;links=1;" + facts)
        try:
            says = set(); p.ask("two"); early = set()
            def look():      # (its window before the mod runs there: moving it then crashes the real game, 2026-12-26)
                two = p.two(); log = os.path.join(w.copy(2), "re2_framework_log.txt")
                if word == "slow" and two and windows(two[0]) and b"[coop8_" not in get(log): early.add(windows(two[0])[0][1:5] + windows(two[0])[0][6:])
            p.till(lambda: look() or says.add(p.said().get("msg")) or p.said().get("id") == str(p.id) and p.said().get("phase") in ("failed", "running"), 30); a = p.phase(ends, secs=1)
            check(name, a is not None and (len(p.two()) == 1) == (ends == "running") and (ends == "running" or "village-coop didn't start" in a["msg"]), (p.said(), p.out()))
            if ends == "running": check("its window isn't touched before the mod runs there", early == {(50, 50, 300, 200, True, False)}, early); check("and then it is in its half", p.till(lambda: windows(p.two()[0])[0][1:5] == (200, 0, 201, 300), 3), windows(p.two()[0])[0])
            if ends == "running": check("and said", any("first start takes a few minutes" in (m or "") for m in says), says)
        finally: p.close()
    how(w, "stubborn"); p = Play(w, "steam=1;user=1;links=1;close=2")
    try:
        p.ask("two"); p.phase("running"); p.ask("one", half=0); check("a game that won't close is ended", p.phase("idle", secs=12) is not None and not p.two(), p.said())
    finally: p.close()
    w.untouched("broken starts")


def crash(w):
    """the game's own crash tool is open and the stopped game with it: noticed at once, the tool is left to the player"""
    fake_exe(w); w.do("prepare")
    for word, before, ends, msg in (("crash", (), "failed", "Player 2's game crashed while it was starting."), ("latecrash", ("running",), "closed", "Player 2's game crashed.")):
        how(w, word); p = Play(w)
        try:
            p.ask("two"); t = time.time(); [p.phase(b) for b in before]; a = p.phase(ends, secs=12)
            check(f"{word}: noticed", a is not None and a["msg"] == msg and time.time() - t < 12, (p.said(), p.out())); check(f"{word}: the stopped game is ended", p.till(lambda: not p.two(), 3))
            r = subprocess.run(["powershell", "-NoProfile", "-Command", "(Get-Process CrashReport -ErrorAction SilentlyContinue | Where-Object { $_.Path -like '%s*' }).Id" % w.base], capture_output=True, text=True).stdout.split()
            check(f"{word}: its crash tool stays", len(r) == 1, r); how(w, "ok"); p.ask("two"); check(f"{word}: and again, beside the old crash tool", p.phase("running") is not None, (p.said(), p.out()))
        finally:
            p.close(); subprocess.run(["powershell", "-NoProfile", "-Command", "Get-Process CrashReport -ErrorAction SilentlyContinue | Where-Object { $_.Path -like '%s*' } | Stop-Process -Force" % w.base], capture_output=True)
    w.untouched("crashes")


def ends(w):
    """who closes when"""
    fake_exe(w); w.do("prepare"); how(w, "die"); p = Play(w, "steam=1;user=1;links=1;gone=3;close=2")
    try:
        p.ask("two"); p.phase("running"); a = p.phase("closed", secs=12)
        check("player 2's game closes by itself: closed, said", a and "Player 2's game has closed" in a["msg"] and p.helpers[0].poll() is None, (p.said(), p.out()))
        how(w, ""); p.ask("two"); check("and comes back", p.phase("running") is not None and len(p.two()) == 1, p.said())
        two = p.two(); p.helpers[0].kill(); p.helpers[0].wait(); time.sleep(0.5); p.ask("two", new=False); p.serve(); time.sleep(2)
        check("the helper killed and started again: it takes over", p.phase("running", secs=12) is not None and p.two() == two, (p.said(), p.two(), two, p.out()))
        p.ask("one", half=0); check("and can close it", p.phase("idle") is not None and not p.two(), p.said())
        p.ask("two"); p.phase("running"); p.helpers[-1].kill(); p.helpers[-1].wait(); p.ask("look"); p.serve(); a = p.phase("idle", secs=15)
        check("a player 2 nobody asks for is closed before anything else", a is not None and not p.two(), (p.said(), p.two(), p.out()))
        p.ask("two"); p.phase("running"); two = p.two(); p.one.kill(); t = time.time(); time.sleep(1.5)
        check("player 1's game gone: player 2's isn't closed at once", p.two() == two); check("but soon", p.till(lambda: not p.two(), 12), p.two())
        check("and the helper ends", p.till(lambda: p.helpers[-1].poll() is not None, 10), p.out())
    finally: p.close()
    p.ask("two"); old = time.time() - 60; os.utime(p.path("want"), (old, old)); a = len(get(os.path.join(w.copy(2), "fake_out.txt")))
    p = Play(w)
    try: p.till(lambda: p.said().get("game") == str(p.one.pid), 15); time.sleep(1.5); check("an old request isn't followed", not p.two() and len(get(os.path.join(w.copy(2), "fake_out.txt"))) == a, p.said()); p.one.kill(); check("nothing open: the helper ends with player 1's game", p.till(lambda: p.helpers[0].poll() is not None, 8), p.out())
    finally: p.close()
    w.untouched("the ends")


groups = dict(games=games, screen=screen, quick=quick, trouble=trouble, crash=crash, broken=broken, ends=ends, files=files, half=half, readonly=readonly, saves=saves, accounts=accounts, check=checks, remove=remove, rects=rects, names=names)
picked = [a for a in sys.argv[1:] if a in groups]
if not picked:
    ps = [(g, subprocess.Popen([sys.executable, "-I", "-X", "utf8", os.path.abspath(__file__), g], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)) for g in groups]
    outs = [p.communicate()[0] for _, p in ps]
    print("\n".join("\n".join(o.strip().splitlines()[:-1]) for o in outs))
    n = [re.search(r"helper (\d+)/(\d+)", o) for o in outs]
    print(f"split screen helper {sum(int(m.group(1)) for m in n if m)}/{sum(int(m.group(2)) for m in n if m)}" + ("" if all(n) else ", a group broke off"))
    sys.exit(0 if all(p.returncode == 0 for _, p in ps) else 1)
for g in picked:
    base = tempfile.mkdtemp(prefix="vcsplit-")
    try:
        print("--", g, flush=True); groups[g](World(base))
    finally:
        shutil.rmtree(base, ignore_errors=True)
print(f"split screen helper {sum(rows)}/{len(rows)}")
sys.exit(0 if all(rows) else 1)
