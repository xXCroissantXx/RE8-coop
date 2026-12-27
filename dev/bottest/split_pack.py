"""split_pack.py (dev test): the real package in a game folder of its own, C:\\RE8-split-test (hard links to the installed game's big files; the installed
game and its mod aren't touched). Player 1's game there saves NOTHING (the save guard); player 2's copy, made by the package's own helper, saves into
win64_save_split2 only (the owner approved that folder 2026-12-26).
    python -I split_pack.py make                 the folder, and every save backed up
    python -I split_pack.py install <package>    Install.cmd of the unpacked package, the dev bridge and the save guard
    python -I split_pack.py ini FullScreen 180   how player 1's game starts (config.ini), as on the owner's PC
    python -I split_pack.py start                player 1's game to its main menu
    python -I split_pack.py check                the normal saves and the installed game as they were
"""
import hashlib, json, os, re, shutil, subprocess, sys, threading, time
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
os.environ["COOP8_PACK"] = "1"
import split_real, v8bots  # noqa: E402

REAL = r"C:\Program Files (x86)\Steam\steamapps\common\Resident Evil Village BIOHAZARD VILLAGE"
BASE = r"C:\RE8-split-test"
GAME = os.path.join(BASE, os.path.basename(REAL))
WAS = os.path.join(BASE, "installed_game.json")
SMALL = (".ini", ".txt", ".cache", ".json")


def installed():
    """every file of the installed game: size and time, and the small ones' content"""
    o = {}
    for dp, _, fs in os.walk(REAL):
        for f in fs:
            p = os.path.join(dp, f); st = os.stat(p)
            o[os.path.relpath(p, REAL)] = [st.st_size, st.st_mtime_ns] + ([hashlib.sha256(open(p, "rb").read()).hexdigest()] if st.st_size < 5e6 else [])
    return o


def make():
    if os.path.exists(BASE):
        raise SystemExit(BASE + " is there already")
    os.makedirs(GAME)
    json.dump(installed(), open(WAS, "w"))
    if not os.path.exists(split_real.KEEP):
        json.dump(split_real.normal(), open(split_real.KEEP, "w"))
    for acct in os.listdir(v8bots.STEAM_USERDATA):
        src = os.path.join(v8bots.STEAM_USERDATA, acct, "1196590")
        if os.path.isdir(src):
            shutil.copytree(src, os.path.join(r"C:\RE8-coop-save-backups", time.strftime("%Y-%m-%d_%H%M%S_split_pack"), acct))
    n = 0
    for dp, ds, fs in os.walk(REAL):
        rel = os.path.relpath(dp, REAL)
        if rel == ".":
            ds.remove("reframework")
        for f in fs:
            if f.startswith(("re2_framework_log", "reframework_", "dinput8", "re2_fw", "ref_")):
                continue
            to = os.path.join(GAME, rel, f); os.makedirs(os.path.dirname(to), exist_ok=True); n += 1
            (shutil.copy2 if f.lower().endswith(SMALL) else os.link)(os.path.join(dp, f), to)
    with open(os.path.join(GAME, "steam_appid.txt"), "w") as f:      # (without it Steam starts the installed game instead of this one)
        f.write("1196590")
    print(n, "files; the saves are backed up")


def install(pkg):
    r = subprocess.run(["cmd", "/c", os.path.join(pkg, "Install.cmd"), "-GameDir", GAME, "-NoPause"], capture_output=True, text=True, stdin=subprocess.DEVNULL, timeout=100)
    print("installer exit", r.returncode, "|", " | ".join(r.stdout.strip().splitlines()[-4:]))
    for f in ("coop8_dev.lua", "coop8_saveguard.lua"):
        shutil.copy2(os.path.join(HERE, "..", f), os.path.join(GAME, "reframework", "autorun"))
    with open(os.path.join(GAME, "reframework", "data", "coop8_nosave.txt"), "w") as f:
        f.write("test: saving blocked\n")
    with open(os.path.join(BASE, "package.txt"), "w") as f:
        f.write(os.path.abspath(pkg))


def ini(mode, display):
    p = os.path.join(GAME, "config.ini"); t = open(p, encoding="utf-8", newline="").read()
    for k, v in (("WindowMode", mode), ("FullScreenDisplayMode", display)):
        t, n = re.subn(r"(?m)^(%s\s*=\s*).*?(\r?)$" % k, lambda m: m[1] + v + m[2], t); print(k, v, n)
    open(p, "w", encoding="utf-8", newline="").write(t)


def running(folder):
    r = subprocess.run(["powershell", "-NoProfile", "-Command", "Get-Process re8 -ErrorAction SilentlyContinue | ForEach-Object { \"$($_.Id)|$($_.Path)\" }"], capture_output=True, text=True).stdout
    return [int(l.split("|")[0]) for l in r.splitlines() if l.strip().lower().endswith("|" + os.path.join(folder, "re8.exe").lower())]


def watch():
    """the installed game opening while ours starts is a mistake of this test: said loudly, and ours is given up"""
    for _ in range(30):
        time.sleep(1)
        if running(REAL):
            print("THE INSTALLED GAME WAS OPENED: stopping this test. It is left as it is", running(REAL), flush=True); os._exit(9)


def start():
    if not os.path.exists(os.path.join(GAME, "reframework", "data", "coop8_nosave.txt")) or not os.path.exists(os.path.join(GAME, "reframework", "autorun", "coop8_saveguard.lua")):
        raise SystemExit("no save guard in player 1's game: not started")
    if not os.path.exists(os.path.join(GAME, "steam_appid.txt")):
        raise SystemExit("no steam_appid.txt: Steam would open the installed game instead (it did, 2026-12-26): not started")
    before = running(REAL)
    if before:
        raise SystemExit(f"the installed game is running ({before}): not started")
    threading.Thread(target=watch, daemon=True).start()
    import title_only
    sys.exit(title_only.main("A"))


def check():
    a, b = json.load(open(WAS)), installed()
    bad = [k for k in sorted(set(a) | set(b)) if a.get(k) != b.get(k)]
    print("the installed game:", "as it was" if not bad else f"CHANGED {bad[:10]}", len(a), "files")
    return split_real.check() and not bad


if __name__ == "__main__":
    {"make": make, "install": install, "ini": ini, "start": start, "check": check}[sys.argv[1]](*sys.argv[2:])
