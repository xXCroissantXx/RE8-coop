"""t_crib.py (dev only, two games): the prologue. Rose asleep in her crib is a scene that never ends by itself (c10e050_01/02 in turns,
~50 s a round) and leaves the player free. The friend standing upstairs must still get the dinner scene when the host walks into the kitchen,
and must follow to the village. (Until 2026-12-24 the loop held the friend's story for good.)
    bash fresh.sh; python -I -X utf8 -u t_crib.py"""
import sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
from hwlib import lua, snip  # noqa: E402
import main_pair  # noqa: E402

ok = n = 0


def check(what, good, more=""):
    global ok, n
    n += 1
    ok += bool(good)
    print(("PASS " if good else "FAIL ") + what + (": " + str(more) if more != "" else ""), flush=True)


def look(c):
    return lua(c, snip("_scene_look.lua"))


def until(c, good, secs):
    end, s = time.time() + secs, ""
    while time.time() < end:
        s = look(c)
        if good(s):
            return True, s
        time.sleep(1)
    return False, s


def push(c):
    return lua(c, "local m = sdk.get_managed_singleton('app.LevelFlowManager') return tostring(pcall(m.call, m, 'sendNextNode', 'c01_Main'))")


if not main_pair.pair("Chapter1"):
    sys.exit("no pair")
for _ in range(8):
    s = look("A")
    if "c01_Main=300" in s:
        break
    push("A")
    until("A", lambda s: "c01_Main=300" in s, 20)
until("B", lambda s: "c01_Main=300" in s, 60)
push("A")           # Rose is in her crib
g, s = until("B", lambda s: "c01_Main=400" in s and "c10e050_0" in s, 40)
check("the friend stands by the crib, Rose's sleep running", g, s)
time.sleep(25)
s = look("B")
check("... which isn't a scene our player is in", "c10e050_0" in s and "ours=false" in s, s)
lua("A", "return B.warp(-2.85, -500.0, -3.76)")
g, s = until("A", lambda s: "c10e200" in s or "c10e300" in s, 30)
check("the host is at dinner", g, s)
g, s = until("B", lambda s: "c10e200" in s or "c10e300" in s or "c01_Main=450" in s or "Chapter2_1" in s, 45)
check("the friend gets the scene too", g, s)
g, s = until("A", lambda s: "c02_1_Main" in s, 300)      # (dinner and what follows: 235 s)
check("the host is on the way to the village", g, s)
g, s = until("B", lambda s: "c02_1_Main" in s, 90)
check("so is the friend", g, s)
print("CRIB %d/%d" % (ok, n))
