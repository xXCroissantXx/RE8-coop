"""split_real.py (dev test, REAL WRITES: only with the owner's yes, given 2026-12-26 for the split-screen design's save test).
One copy saves into remote/win64_save_split1 or 2 only (snip/_splitguard.lua); the normal folder's files are hashed before and after.
    python -I split_real.py start B 2      python -I split_real.py check      python -I split_real.py stop"""
import json, os, shutil, subprocess, sys, threading
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import start_pair as sp, v8bots, title_only  # noqa: E402

KEEP = os.path.join(HERE, "results", "split_real_before.json")


def normal():
    return {k: v for k, v in v8bots.savehash().items() if os.path.basename(k) not in sp.STEAM_BOOKKEEPING and "win64_save_split" not in k}


def check():
    b, a = json.load(open(KEEP)), normal()
    bad = [k for k in set(a) | set(b) if a.get(k) != b.get(k)]
    print("normal saves:", "identical" if not bad else f"CHANGED {bad}", len(b), "files")
    return not bad


def files(c):
    d = sp.COPIES[c]["dir"]
    return (os.path.join(d, "reframework", "autorun", "zz_splitguard.lua"), os.path.join(d, "reframework", "data", "splitsave_target.txt"),
            os.path.join(d, "reframework", "data", "splitsave_log.txt"))


def start(c, n):
    if sp.copy_pids():
        raise SystemExit("a copy is running: not run")
    if not os.path.exists(KEEP):
        json.dump(normal(), open(KEEP, "w"))
    if not check():
        raise SystemExit("not run")
    sp.prepare(only=c)
    script, target, log = files(c)
    if os.path.exists(log):
        os.remove(log)
    shutil.copy2(os.path.join(HERE, "snip", "_splitguard.lua"), script)
    with open(target, "w") as f:
        f.write(f"./win64_save_split{n}")
    d = sp.COPIES[c]["dir"]
    open(os.path.join(d, "reframework", "data", "coop8_nosave.txt"), "w").close()      # (the normal guard blocks every folder)
    subprocess.Popen([os.path.join(d, "re8.exe")], cwd=d, close_fds=True, creationflags=0x00000008 | 0x00000200)
    title_only.mute(c, 60)
    print("started")


def stop():
    sp.down()
    for c in ("A", "B"):
        for p in files(c)[:2]:
            if os.path.exists(p):
                os.remove(p)
        with open(os.path.join(sp.COPIES[c]["dir"], "reframework", "data", "coop8_nosave.txt"), "w") as f:
            f.write("bot run: saving blocked\n")
    check()


if __name__ == "__main__":
    {"start": lambda: start(sys.argv[2], int(sys.argv[3])), "check": check, "stop": stop}[sys.argv[1]]()
