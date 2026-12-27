"""split_pack.py (dev test, REAL SAVES into the two split-screen folders: the owner approved those 2026-12-26): the real package and its launcher
on a game folder of its own, C:\\RE8-split-test (hard links to the installed game's big files; the installed game and its mod aren't touched).
    python -I split_pack.py make                 the folder, and every save backed up
    python -I split_pack.py install <package>    Install.cmd of the unpacked package, and the dev bridge
    python -I split_pack.py do "<steps>"         the launcher without its window: start;ready;dump;stop ... (split-screen.ps1 -Do play)
    python -I split_pack.py check                the normal saves and the installed game as they were
"""
import hashlib, json, os, shutil, subprocess, sys, threading, time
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
    print(n, "files; the saves are backed up")


def install(pkg):
    r = subprocess.run(["cmd", "/c", os.path.join(pkg, "Install.cmd"), "-GameDir", GAME, "-NoPause"], capture_output=True, text=True, stdin=subprocess.DEVNULL, timeout=100)
    print("installer exit", r.returncode, "|", " | ".join(r.stdout.strip().splitlines()[-4:]))
    shutil.copy2(os.path.join(HERE, "..", "coop8_dev.lua"), os.path.join(GAME, "reframework", "autorun"))
    with open(os.path.join(BASE, "package.txt"), "w") as f:
        f.write(os.path.abspath(pkg))


def do(steps, *more):
    pkg = open(os.path.join(BASE, "package.txt")).read()
    if "start" in steps:
        threading.Thread(target=mute, daemon=True).start()
    with open(os.path.join(BASE, "said.txt"), "w+", encoding="utf-8", errors="replace") as f:
        r = subprocess.run(["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", os.path.join(pkg, "split-screen.ps1"), "-NoWindow", "-Do", "play", "-GameDir", GAME,
                            "-Steps", steps, "-Bounds", "0,0,1600,900", *more], stdout=f, stderr=subprocess.STDOUT, stdin=subprocess.DEVNULL)
        f.seek(0)
        print("exit", r.returncode, f.read().strip())


def mute():
    while True:
        subprocess.run(["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", os.path.join(HERE, "mute_bots.ps1")], capture_output=True)
        time.sleep(4)


def check():
    a, b = json.load(open(WAS)), installed()
    bad = [k for k in sorted(set(a) | set(b)) if a.get(k) != b.get(k)]
    print("the installed game:", "as it was" if not bad else f"CHANGED {bad[:10]}", len(a), "files")
    return split_real.check() and not bad


if __name__ == "__main__":
    {"make": make, "install": install, "do": do, "check": check}[sys.argv[1]](*sys.argv[2:])
