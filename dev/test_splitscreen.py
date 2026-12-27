"""test_splitscreen.py (dev, 2026-12-26): the split-screen launcher (split-screen.ps1), its file work and its rules, against a made-up
Steam library and saves in a temp folder. No game, no Steam, no window: -Do <what> runs one step and prints its answer.
    python -I dev/test_splitscreen.py [choices] [room] [games] [trouble] [broken] [files] [half] [readonly] [saves] [accounts] [check] [remove] [rects] [names]
(without a name: all of them, side by side)"""
import ctypes, hashlib, json, os, re, shutil, stat, subprocess, sys, tempfile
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


def tree(d):
    return {os.path.relpath(os.path.join(dp, f), d).replace("\\", "/"): hashlib.sha256(get(os.path.join(dp, f))).hexdigest() for dp, _, fs in os.walk(d) for f in fs}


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
        put(os.path.join(s.game, "reframework/data/coop8/view_fps.png"), "png")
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
            r = subprocess.run(["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", PS1, "-NoWindow", "-Do", *what, "-GameDir", s.game, "-TestRemote", o.get("remote", s.remote),
                                "-TestFacts", o.get("facts", "steam=1;user=1;re8=0;links=1")], stdout=f, stderr=subprocess.STDOUT, stdin=subprocess.DEVNULL, timeout=100)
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
    for n in (1, 2):
        c = w.copy(n)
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
    c = w.copy(1)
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
    check("broken off: no game in the half-made copy that could be opened", not os.path.exists(os.path.join(w.copy(1), "re8.exe")))
    free(); code, out = w.do("prepare")
    check("the next start finishes it", code == 0 and all(os.path.exists(os.path.join(w.copy(n), "re8.exe")) for n in (1, 2)), out)
    os.remove(os.path.join(w.copy(1), "reframework", "autorun", "coop8_menu.lua")); free = w.locked(os.path.join(w.copy(1), "dlc", "re_dlc_stm_1.pak"))
    w.do("remove")
    check("taking it away breaks off: the game went first", not os.path.exists(os.path.join(w.copy(1), "re8.exe")))
    free(); w.untouched("copying that broke off")


def readonly(w):
    """files the player made read-only (a common tip to keep graphics settings), and settings of other mods in folders of their own"""
    put(os.path.join(w.game, "someones_mod", "settings.ini"), "a=1"); w.before = (tree(w.game), w.before[1])
    ro = [os.path.join(w.game, f) for f in ("config.ini", "re2_fw_config.txt", "re8.exe")] + [os.path.join(w.remote, "win64_save", "data000.bin")]
    for f in ro: os.chmod(f, stat.S_IREAD)
    for i in (1, 2):
        code, out = w.do("prepare"); check(f"read-only settings: start {i}", code == 0, out)
    code, out = w.do("saves"); check("a read-only save", code == 0, out)
    code, out = w.do("saves", "-Again"); check("a read-only save, again", code == 0, out)
    can = lambda f: bool(os.stat(f).st_mode & stat.S_IWRITE)
    check("the copies' own can be written", all(can(os.path.join(w.copy(1), f)) for f in ("config.ini", "re2_fw_config.txt")) and can(os.path.join(w.remote, "win64_save_split1", "data000.bin")))
    a, b = os.path.join(w.copy(1), "someones_mod", "settings.ini"), os.path.join(w.game, "someones_mod", "settings.ini")
    check("settings in a folder are the copy's own too", os.path.exists(a) and not os.path.samefile(a, b))
    code, out = w.do("remove"); check("remove with read-only files", code == 0, out)
    check("the player's own files stay read-only", not any(can(f) for f in ro), [f for f in ro if can(f)])
    for f in ro: os.chmod(f, stat.S_IREAD | stat.S_IWRITE)
    w.untouched("read-only files")


def accounts(w):
    """two Steam accounts on one PC: each has its own saves, and the notes that belong to them"""
    other = os.path.join(w.base, "remote2")
    for f in ("data00-1.bin", "data000.bin"): put(os.path.join(other, "win64_save", f), "other " + f)
    A, B = dict(facts="steam=1;user=11;re8=0;links=1"), dict(facts="steam=1;user=22;re8=0;links=1", remote=other)
    kit = [os.path.join(w.copy(n), "reframework/data/coop8_kit.txt") for n in (1, 2)]
    w.do("prepare"); w.do("saves", **A)
    put(kit[0], "A's kit after play"); put(kit[1], "A's player 2")
    code, out = w.do("saves", **B)
    check("another account: starts with its own", code == 0 and get(kit[0]) == b"kit" and not os.path.exists(kit[1]), (out, os.path.exists(kit[1])))
    put(kit[0], "B's kit after play")
    code, out = w.do("saves", **A)
    check("the first one again: its notes are back", code == 0 and get(kit[0]) == b"A's kit after play" and os.path.exists(kit[1]) and get(kit[1]) == b"A's player 2", (out, get(kit[0])))
    code, out = w.do("saves", **B)
    check("and the other's", code == 0 and get(kit[0]) == b"B's kit after play" and not os.path.exists(kit[1]), (out, get(kit[0])))
    for v, want in (("5", "5"), ("-2147483000", "2147484296"), ("0", "0")):      # (Windows' registry gives a number above 2^31 as a negative one)
        code, out = w.do("user", "-Name", v); check(f"Steam's account number {v}", out == want, out)
    w.untouched("two accounts")


def saves(w):
    w.do("prepare")
    code, out = w.do("saves")
    s = lambda n: tree(os.path.join(w.remote, f"win64_save_split{n}"))
    check("saves", code == 0, out)
    check("player 1 gets every save", s(1) == w.before[1], s(1))
    check("player 2 only the system file", s(2) == {"data00-1.bin": w.before[1]["data00-1.bin"]}, s(2))
    d = [os.path.join(w.copy(n), "reframework/data") for n in (1, 2)]
    check("the notes that belong to the saves go with them, to player 1", [os.path.exists(os.path.join(x, f)) for x in d for f in ("coop8_kit.txt", "coop8_coopsaves.txt")] == [True, True, False, False])
    w.untouched("the saves' first copy")
    put(os.path.join(w.remote, "win64_save_split1", "data003Slot.bin"), "played on"); put(os.path.join(w.remote, "win64_save_split2", "data004Slot.bin"), "player 2's")
    a, b = s(1), s(2)
    put(os.path.join(w.remote, "win64_save", "data005Slot.bin"), "a newer normal save"); w.before = (w.before[0], tree(os.path.join(w.remote, "win64_save")))
    code, out = w.do("saves")
    check("a second start changes no save", code == 0 and (s(1), s(2)) == (a, b), out)
    put(os.path.join(w.copy(1), "reframework/data/coop8_kit.txt"), "kit after play")
    code, out = w.do("saves", "-Again")
    check("again: player 1's are the newest normal saves", code == 0 and s(1) == w.before[1], (out, s(1)))
    check("again: player 2's stay", s(2) == b)
    check("again: with the notes that go with them", get(os.path.join(w.copy(1), "reframework/data/coop8_kit.txt")) == b"kit")
    kept = os.path.join(w.copy(1), "split-screen save backups")
    olds = [tree(os.path.join(kept, d)) for d in os.listdir(kept)] if os.path.isdir(kept) else []
    check("again: the replaced ones are backed up first", len(olds) == 1 and all(a[k] == olds[0].get("win64_save_split1/" + k) for k in a), olds)
    w.untouched("again")
    # copying that breaks off isn't taken for done
    for again in ((), ("-Again",)):
        if not again: shutil.rmtree(os.path.join(w.remote, "win64_save_split1"))
        steam = os.path.join(w.copy(1), "village-coop-split-steam.txt")
        if os.path.exists(steam): os.remove(steam)
        put(os.path.join(w.remote, "win64_save", "data000.bin"), "newer" + str(again)); w.before = (w.before[0], tree(os.path.join(w.remote, "win64_save")))
        free = w.locked(os.path.join(w.remote, "win64_save", "data001Slot.bin")); code, out = w.do("saves", *again); free()
        check(f"a save held by another program {again}: said", code != 0, out)
        code, out = w.do("saves")
        check(f"and the next start copies them all {again}", code == 0 and s(1) == w.before[1], (out, s(1)))
        told = get(steam).decode().split() if os.path.exists(steam) else []
        check(f"and tells Steam about them all {again}", all("+win64_save_split1/" + k in told for k in w.before[1]), told)
    code, out = w.do("saves", "-Again", facts="steam=1;user=1;re8=1;links=1")
    check("not while Village runs", code != 0 and "running" in out, out)


def checks(w):
    ok = "steam=1;user=1;re8=0;links=1"
    for name, facts, inputs, words in (
            ("all well", ok, "keyboard,pad", None), ("two controllers", ok, "pad,pad", None),
            ("Steam isn't running", ok.replace("steam=1", "steam=0"), "keyboard,pad", "Start Steam"), ("nobody signed in", ok.replace("user=1", "user=0"), "keyboard,pad", "sign in"),
            ("Village runs", ok.replace("re8=0", "re8=1"), "keyboard,pad", "running"), ("no hard links", ok.replace("links=1", "links=0"), "keyboard,pad", "NTFS"),
            ("both on the keyboard", ok, "keyboard,keyboard", "keyboard")):
        code, out = w.do("check", "-Inputs", inputs, facts=facts)
        check("check: " + name, (code == 0) if words is None else (code != 0 and words in out and len(out) < 300), (code, out))
    p = os.path.join(w.game, "reframework/autorun/coop8_split.lua"); b = get(p); os.remove(p)
    code, out = w.do("check", "-Inputs", "keyboard,pad"); check("check: no mod", code != 0 and "Install.cmd" in out, (code, out)); put(p, b)
    w.untouched("the checks")


def remove(w):
    w.do("prepare"); w.do("saves")
    put(os.path.join(w.copy(1), "reframework/data/coop8_kit.txt"), "kit after play")
    shutil.rmtree(w.copy(2)); put(os.path.join(w.copy(2), "holiday.jpg"), "mine")
    a = tree(os.path.join(w.remote, "win64_save_split1"))
    code, out = w.do("remove")
    left = set(tree(w.copy(1)))
    check("remove: only the notes and markers stay", code == 0 and "village-coop-split-copy.txt" in left and "reframework/data/coop8_kit.txt" in left
          and all(f == "village-coop-split-copy.txt" or f.startswith(("reframework/data/", "split-screen save backups/")) for f in left), (out, left))
    check("remove: a folder that isn't ours stays", tree(w.copy(2)) == {"holiday.jpg": hashlib.sha256(b"mine").hexdigest()})
    check("remove: the split-screen saves stay, said where", tree(os.path.join(w.remote, "win64_save_split1")) == a and "win64_save_split1" in out, out)
    w.untouched("remove")
    shutil.rmtree(w.copy(2))
    code, out = w.do("prepare")
    check("installed again: the notes are picked up", code == 0 and get(os.path.join(w.copy(1), "reframework/data/coop8_kit.txt")) == b"kit after play" and os.path.exists(os.path.join(w.copy(1), "re8.exe")), out)


def rects(w):
    for layout, b, want in (("stacked", "0,0,2560,1440", "0,0,2560,720 0,720,2560,720"), ("side", "0,0,2560,1440", "0,0,1280,1440 1280,0,1280,1440"),
                            ("stacked", "0,0,1920,1081", "0,0,1920,540 0,540,1920,541"), ("side", "-1921,0,1921,1080", "-1921,0,960,1080 -961,0,961,1080"),
                            ("monitors", "0,0,2560,1440;2560,0,1920,1080", "0,0,2560,1440 2560,0,1920,1080")):
        code, out = w.do("rects", "-Layout", layout, "-Bounds", b)
        check(f"{layout} on {b}", code == 0 and out == want, out)


def names(w):
    for n, want in (("win64_save_split1/data00-1.bin", 1), ("win64_save_split2/data003Slot.bin", 1), ("win64_save_split1/data000.bin", 1), ("win64_save/data00-1.bin", 0), ("win64_save_split3/data000.bin", 0),
                    ("win64_save_split1/../win64_save/data000.bin", 0), ("win64_save_split1/data000.bin.exe", 0), ("win64_save_split1/data000.bin\nx", 0), ("", 0)):
        code, out = w.do("name", "-Name", n)
        check(f"Steam gets {n!r}: {bool(want)}", out == str(bool(want)), out)


FAKE = r"""
using System; using System.IO; using System.Windows.Forms;
static class Fake {
    // stands in for the game: a window, and the split script's status file. fake.txt beside it: "silent" (never says ready), "slow" (REFramework's first start: its log, ready after 6 s), "stuck" (its log only, once), "nosplit" (its log goes on, with other scripts' lines), "stubborn" (won't close), "die" (goes by itself)
    [STAThread] static void Main() {
        string dir = AppDomain.CurrentDomain.BaseDirectory, data = Path.Combine(dir, "reframework\\data"), how = File.Exists(dir + "fake.txt") ? File.ReadAllText(dir + "fake.txt").Trim() : "";
        File.AppendAllText(dir + "fake_out.txt", "started appid=" + Environment.GetEnvironmentVariable("SteamAppId") + " cwd=" + (Environment.CurrentDirectory.TrimEnd('\\') == dir.TrimEnd('\\')) + "\n");
        var f = new Form { Text = "Resident Evil Village", StartPosition = FormStartPosition.Manual, Left = 50, Top = 50, Width = 300, Height = 200, ShowInTaskbar = false };
        var t = new Timer { Interval = 300 }; int n = 0;
        if (how != "silent") File.WriteAllText(dir + "re2_framework_log.txt", "REFramework");
        t.Tick += (o, e) => { n++;
            if (how == "slow" || how == "nosplit") using (var l = new StreamWriter(new FileStream(dir + "re2_framework_log.txt", FileMode.Append, FileAccess.Write, FileShare.ReadWrite))) l.WriteLine(how == "slow" ? "Generating" : "[info] [coop8_menu] hello");
            if (how != "silent" && how != "stuck" && how != "nosplit" && (how != "slow" || n > 20)) File.WriteAllText(Path.Combine(data, "coop8_split_status.txt"), File.ReadAllText(Path.Combine(data, "coop8_split_copy.txt")).Trim() + "\nready=1\nsave=ok\npad=none\ntime=" + DateTimeOffset.UtcNow.ToUnixTimeSeconds() + "\nend=1\n");
            if (how == "die" && n > 8) Environment.Exit(0); };
        f.FormClosing += (o, e) => { File.AppendAllText(dir + "fake_out.txt", "asked to close\n"); if (how == "stubborn") e.Cancel = true; };
        f.Shown += (o, e) => t.Start(); Application.Run(f);
    }
}
"""


def fake_game(w):
    """re8.exe a stand-in with a small window -> run(steps): what the launcher did"""
    os.remove(os.path.join(w.game, "re8.exe")); put(os.path.join(w.base, "fake.cs"), FAKE)
    subprocess.run(["powershell", "-NoProfile", "-Command", "Add-Type -Path '%s' -OutputAssembly '%s' -OutputType WindowsApplication -ReferencedAssemblies System.Windows.Forms,System.Drawing,System" %
                    (os.path.join(w.base, "fake.cs"), os.path.join(w.game, "re8.exe"))], check=True, capture_output=True)
    w.before = (tree(w.game), w.before[1])
    def run(steps, inputs="keyboard,pad", **o):
        code, out = w.do("play", "-Steps", steps, "-Inputs", inputs, "-Layout", "side", "-Bounds", "0,0,401,300", **o)
        return code, out, [json.loads(l[1:]) for l in out.splitlines() if l.startswith("#")]
    return run


def games(w):
    """starting, placing, one closing, starting it again, the launcher opened again, stopping. The windows are small and show for some seconds"""
    run = fake_game(w)
    data = lambda n: os.path.join(w.copy(n), "reframework/data")
    code, out, d = run("start;ready;wait 1;dump;wait 6;dump;stop;dump")
    ok = code == 0 and len(d) == 3
    check("both start, then stop", ok, out)
    if ok:
        a, b, c = d
        check("each in its half, no frame", [p["rect"] for p in a["players"]] == ["0,0,200,300", "200,0,201,300"] and not any(p["frame"] for p in a["players"]), a)
        check("a controller player's window can't take the keyboard", [p["noactivate"] for p in a["players"]] == [False, True], a)
        check("running, said", a["phase"] == "running" and "Both games are running" in a["msg"], a["msg"])
        check("stopped, said", c["phase"] == "idle" and not any(p["alive"] for p in c["players"]), c)
    for n in (1, 2):
        o = get(os.path.join(w.copy(n), "fake_out.txt")).decode()
        check(f"player {n}: Steam's id and own folder, asked to close", o == "started appid=1196590 cwd=True\nasked to close\n", o)
        t = dict(l.split("=", 1) for l in get(os.path.join(data(n), "coop8_split.txt")).decode().split())
        check(f"player {n}: its settings", (t["v"], t["player"], t["players"], t["inputs"], t["fps"], t["light"], t["sound"], t["end"]) == ("1", str(n), "2", "keyboard,pad", "60", "0", "p1", "1") and int(t["time"]) > 1.7e9, t)
    code, out, d = run("start;ready;kill 2;wait 1;dump;start;ready;dump;stop")
    check("one closed: the other goes on, said", len(d) == 2 and d[0]["phase"] == "running" and d[0]["players"][0]["alive"] and not d[0]["players"][1]["alive"] and "Player 2's game has closed" in d[0]["msg"], out)
    check("and starts again beside the same other", len(d) == 2 and d[1]["players"][1]["alive"] and d[1]["players"][0]["pid"] == d[0]["players"][0]["pid"] and "Both games are running" in d[1]["msg"], out)
    code, out, d = run("start;ready;leave")
    code, out = w.do("remove")
    check("the copies aren't removed while a game in them is open", code == 1 and "still open" in out and os.path.exists(os.path.join(w.copy(1), "dinput8.dll")), out)
    code, out, d2 = run("dump;stop;dump")
    check("the launcher closed and opened again finds both games", len(d2) == 2 and all(p["alive"] for p in d2[0]["players"]) and d2[0]["phase"] == "running" and not any(p["alive"] for p in d2[1]["players"]), out)
    w.untouched("all that")


def trouble(w):
    run = fake_game(w); w.do("prepare")
    code, out, d = run("start;ready;wait 1;dump;stop", inputs="pad,pad")
    check("two controllers: no keyboard to take, so either window can be clicked", len(d) == 1 and [p["noactivate"] for p in d[0]["players"]] == [False, False], out)
    put(os.path.join(w.copy(1), "fake.txt"), "silent")
    code, out, d = run("start;ready;dump", facts="steam=1;user=1;re8=0;links=1;wait=4")
    check("a game that never says its saves are its own is closed, said", len(d) == 1 and not any(p["alive"] for p in d[0]["players"]) and "village-coop didn't start" in d[0]["msg"] and d[0]["phase"] == "idle", out)
    put(os.path.join(w.copy(1), "fake.txt"), "slow")
    code, out, d = run("start;wait 5;dump;ready;dump;stop", facts="steam=1;user=1;re8=0;links=1;wait=3;quiet=3;ready=30")
    check("a slow first start (REFramework sets itself up) is waited for, said", len(d) == 2 and "first start takes a few minutes" in d[0]["msg"] and d[0]["players"][0]["alive"] and "Both games are running" in d[1]["msg"], out)
    put(os.path.join(w.copy(1), "fake.txt"), "stuck")
    code, out, d = run("start;ready;dump", facts="steam=1;user=1;re8=0;links=1;wait=3;ready=7")
    check("but not for ever", len(d) == 1 and not any(p["alive"] for p in d[0]["players"]) and "village-coop didn't start" in d[0]["msg"], out)
    w.untouched("slow and stuck games")


def broken(w):
    """REFramework is there, the mod isn't: an ordinary game on the normal saves must not stay open"""
    run = fake_game(w); w.do("prepare")
    put(os.path.join(w.copy(1), "fake.txt"), "stuck")
    code, out, d = run("start;wait 9;dump", facts="steam=1;user=1;re8=0;links=1;wait=3;quiet=4;ready=60")
    check("REFramework stopped before the mod: closed soon, said", len(d) == 1 and not any(p["alive"] for p in d[0]["players"]) and "village-coop didn't start" in d[0]["msg"], out)
    put(os.path.join(w.copy(1), "fake.txt"), "nosplit")
    code, out, d = run("start;wait 9;dump", facts="steam=1;user=1;re8=0;links=1;wait=4;quiet=30;ready=60")
    check("the mod's other scripts run, this one doesn't: closed soon too", len(d) == 1 and not any(p["alive"] for p in d[0]["players"]) and "village-coop didn't start" in d[0]["msg"], out)
    put(os.path.join(w.copy(1), "fake.txt"), "stubborn")
    code, out, d = run("start;ready;stop;dump", facts="steam=1;user=1;re8=0;links=1;wait=20;close=2")
    check("a game that won't close is ended", len(d) == 1 and not any(p["alive"] for p in d[0]["players"]), out)
    put(os.path.join(w.copy(1), "fake.txt"), "die")
    code, out, d = run("start;ready;wait 4;dump;stop")
    check("player 1's game gone: player 2's goes on, said", len(d) == 1 and d[0]["players"][1]["alive"] and "Player 1's game has closed" in d[0]["msg"], out)
    code, out, d = run("start;dump", inputs="keyboard,keyboard")
    check("not started when a rule says no", len(d) == 1 and not any(p["alive"] for p in d[0]["players"]) and "Only one player" in d[0]["msg"], out)
    w.untouched("all that")


def choices(w):
    f = os.path.join(w.base, "choices.json")
    default = dict(p1="keyboard", p2="pad", layout="stacked", monitor=1, fps=60, light=False, sound="p1")
    def read(text):
        if text is None:
            if os.path.exists(f): os.remove(f)
        else: put(f, text)
        code, out = w.do("choices", "-TestChoices", f)
        return json.loads(out) if code == 0 else out
    check("never chosen", read(None) == default, read(None))
    check("remembered", read('{"p1":"pad","p2":"keyboard","layout":"side","monitor":2,"fps":90,"light":true,"sound":"both"}') == dict(p1="pad", p2="keyboard", layout="side", monitor=2, fps=90, light=True, sound="both"))
    for bad in ("", "{", "[1,2]", '"x"', "null", '{"p1":"keyboard","p2":"keyboard","layout":"round","monitor":-3,"fps":7,"light":"maybe","sound":[1]}'):
        check("nonsense in the file: " + bad[:30], read(bad) == default, read(bad))


def room(w):
    say = lambda gb, *light: w.do("room", "-Name", str(gb), *light)[1]
    check("enough for both", say(40) == "", say(40))
    check("too little: said with the number, Lighter graphics offered", "11 GB" in say(11) and "Lighter graphics" in say(11), say(11))
    check("with Lighter graphics on it isn't asked again", say(11, "-Light") == "", say(11, "-Light"))


groups = dict(choices=choices, room=room, games=games, trouble=trouble, broken=broken, files=files, half=half, readonly=readonly, saves=saves, accounts=accounts, check=checks, remove=remove, rects=rects, names=names)
picked = [a for a in sys.argv[1:] if a in groups]
if not picked:
    ps = [(g, subprocess.Popen([sys.executable, "-I", "-X", "utf8", os.path.abspath(__file__), g], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)) for g in groups]
    outs = [p.communicate()[0] for _, p in ps]
    print("\n".join("\n".join(o.strip().splitlines()[:-1]) for o in outs))
    n = [re.search(r"launcher (\d+)/(\d+)", o) for o in outs]
    print(f"split screen launcher {sum(int(m.group(1)) for m in n if m)}/{sum(int(m.group(2)) for m in n if m)}" + ("" if all(n) else ", a group broke off"))
    sys.exit(0 if all(p.returncode == 0 for _, p in ps) else 1)
for g in picked:
    base = tempfile.mkdtemp(prefix="vcsplit-")
    try:
        print("--", g, flush=True); groups[g](World(base))
    finally:
        shutil.rmtree(base, ignore_errors=True)
print(f"split screen launcher {sum(rows)}/{len(rows)}")
sys.exit(0 if all(rows) else 1)
