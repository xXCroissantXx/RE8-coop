"""pkg_smoke.py (dev only): the real package in the test copies A and B: installed by its own installer, both started, at the main menu.

    python -I pkg_smoke.py <folder of the extracted zip>

The installer removes the dev scripts, the save guard too, and the copies share the owner's save folder: guard and dev bridge are put back BEFORE a
game starts, and without them nothing is started. Then: menu_suite.py B nokeys, load_slot.py, start_pair.py --down.
"""
import filecmp, json, os, shutil, subprocess, sys, threading, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import start_pair as sp
import title_only

pkg = os.path.abspath(sys.argv[1])
if sp.copy_pids():
    sys.exit("a test copy is running: start_pair.py --down first")
sp.take_save_fingerprints()
for c in "AB":
    d = sp.COPIES[c]["dir"]
    r = subprocess.run(["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", os.path.join(pkg, "install-village-coop.ps1"), "-GameDir", d],
                       capture_output=True, text=True, stdin=subprocess.DEVNULL, timeout=50)
    print(f"{c} installer exit {r.returncode}:", " | ".join(r.stdout.strip().splitlines()[-4:]), r.stderr[-300:], flush=True)
    auto, src = os.path.join(d, "reframework", "autorun"), os.path.join(pkg, "reframework", "autorun")
    names = sorted(n for n in os.listdir(src) if n.endswith(".lua"))
    bad = [n for n in names if not os.path.exists(os.path.join(auto, n)) or not filecmp.cmp(os.path.join(src, n), os.path.join(auto, n), False)]
    left = [n for n in os.listdir(auto) if n.startswith("coop8_") and n not in names]
    print(f"{'FAIL' if r.returncode or bad or left else 'PASS'} {c}: {len(names)} scripts as packaged; not the same: {bad}; others left: {left}", flush=True)
    for n in ("coop8_saveguard.lua", "coop8_dev.lua"):
        shutil.copy2(os.path.join(sp.PROJECT, "dev", n), auto)
    with open(os.path.join(d, "reframework", "data", "coop8_nosave.txt"), "w") as f:
        f.write("bot run: saving blocked\n")
    # (the installer sets Steam, the players' link, and keeps the rest; the copies share one Steam account, so theirs is the whole test link:
    #  after a split-screen test A's file had no ports, and A talked to itself, 2026-12-27)
    sp.split_files(c, os.path.join(d, "reframework", "data"))
    with open(os.path.join(d, "reframework", "data", "coopnet_config.json"), "w", encoding="utf-8") as f:
        json.dump({"mode": "udp", "bindHost": "127.0.0.1", "localPort": sp.COPIES[c]["port"], "peerHost": "127.0.0.1", "peerPort": sp.COPIES[c]["peer"],
                   "sendHz": 30, "peerSteamId": "", "steamChannel": 7}, f, indent=2)
    if r.returncode or not os.path.exists(os.path.join(auto, "coop8_saveguard.lua")):
        sys.exit("not started")


def start(c):
    d = sp.COPIES[c]["dir"]
    subprocess.Popen([os.path.join(d, "re8.exe")], cwd=d, close_fds=True, creationflags=0x00000008 | 0x00000200)
    end = time.time() + 30
    while c not in sp.copy_pids():        # (title_only would copy the repo's scripts over the package and start a second game)
        if time.time() > end:
            print(f"FAIL {c}: its process never showed"); return
        time.sleep(0.5)
    threading.Thread(target=title_only.mute, args=(c, 90), daemon=True).start()
    print(("PASS " if title_only.main(c) == 0 else "FAIL ") + c + " at the main menu", flush=True)


# (title_only.main leaves a running copy's files alone)
ts = [threading.Thread(target=start, args=(c,)) for c in "AB"]
for t in ts: t.start()
for t in ts: t.join()
