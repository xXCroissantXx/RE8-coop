"""mech_run.py (dev only): Heisenberg's mech fight from its start, then steps: python -I mech_run.py [nostart] step...
steps: out (both drive out: A first, B when the story has followed), watch=N, near=A|B (that player 9 m off, the other 40 m), fire=A|B:n (real cannon shots),
shell=A|B:n (machine gun shells at his front), both=n (both at once), solo (the link cut: B alone)"""
import subprocess, sys, time
from os.path import abspath, dirname
HERE = dirname(abspath(__file__)); sys.path.insert(0, HERE)
from hwlib import lua, snip  # noqa: E402
from mech_watch import ST  # noqa: E402
PUT, FIRE, SHELL, RIDE = snip("_mech_put.lua"), snip("_mech_fire.lua"), snip("_mech_shell.lua"), snip("_ride.lua")
STEP = "return tostring(coop8_story_flows().c02_7_Main)"


def line(tag=""):
    print("%-10s A %s\n%-10s B %s" % (tag, lua("A", ST), "", lua("B", ST)), flush=True)


def watch(n):
    last = None
    for i in range(n):
        r = (lua("A", ST), lua("B", ST))
        if r != last:
            print("  %2d s A %s\n       B %s" % (i, *r), flush=True)
        last = r; time.sleep(1)


if __name__ == "__main__":
    a = sys.argv[1:]
    if "nostart" not in a:
        print(subprocess.run([sys.executable, "-I", HERE + "/mech_start.py"], capture_output=True, text=True).stdout[-330:])
        for c in "AB":
            print(c, lua(c, snip("_mech_settank.lua")))
        time.sleep(4)
    for s in a:
        k, _, v = s.partition("="); print("--", s, flush=True)
        if k == "out":
            lua("A", "PUT={-270.5,-31.0,242.5} " + PUT)
            for _ in range(25):
                time.sleep(1)
                if lua("B", STEP) == "200":
                    break
            lua("B", "PUT={-270.5,-31.0,239.0} " + PUT); time.sleep(1); line("out")
        elif k == "watch":
            watch(int(v))
        elif k == "near":
            o = "B" if v == "A" else "A"
            lua(o, "PUT={-240.0,-31.0,215.0} " + PUT); lua(v, 'FIRE="place" ' + FIRE); time.sleep(6); line("near " + v)
        elif k == "fire":
            c, n = v.split(":")
            for _ in range(int(n)):
                lua(c, 'FIRE="place" ' + FIRE); time.sleep(.7); lua(c, 'FIRE="cannon" ' + FIRE); time.sleep(1.5)
            line("fired")
        elif k == "duel":                                      # both fire the cannon at the same moment, n times: every hit has to count
            for _ in range(int(v)):
                for c in "AB":
                    lua(c, 'FIRE="place" ' + FIRE)
                time.sleep(.8)
                for c in "AB":
                    lua(c, 'FIRE="cannon" ' + FIRE)
                time.sleep(2.2); line("duel")
        elif k in ("shell", "both"):
            who, n = ("AB", v) if k == "both" else v.split(":")
            for c in who:
                lua(c, "SHELL={cannon=false,n=%s,every=0.1} " % n + SHELL)
            time.sleep(int(n) * .1 + 3); line("shelled")
