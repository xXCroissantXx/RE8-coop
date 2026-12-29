"""lift_back.py [AB: who presses down, who presses up] [wait s] (dev; both fresh in Chapter2_6): the reservoir's lift down together, then up again together, both games recorded frame by frame"""
import sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
import ch_start as cs
from hwlib import lua, snip
P = (-6.5, -45.3, 240.0); KEY = "PropsElevatorController@%.1f,%.1f,%.1f" % P; who, up = sys.argv[1] if len(sys.argv) > 1 else "AA"; wait = float(sys.argv[2]) if len(sys.argv) > 2 else 30
def lift(c): return [l.split("|", 1)[1] for l in lua(c, "EV_DO = nil " + snip("_elev3.lua")).splitlines() if l.startswith(KEY)]
def ride(c, b): print(c, "presses", b, lua(c, f'EV_DO = "{KEY}\\t{b}\\tinner" ' + snip("_elev3.lua")), flush=True)
CC = "local p = B.player():call('getComponent(System.Type)', sdk.typeof('via.physics.CharacterController')):call('get_Position') return string.format('%.2f %.2f %.2f', p.x, p.y, p.z)"
def rec(c, s): lua(c, f"REC_X = {P[0]} REC_ON = {s} " + snip("_rec_lift.lua"))
def show(c):
    out = lua(c, "REC_READ = true " + snip("_rec_lift.lua")).splitlines(); print(f"-- {c}: {len(out)} changes"); step = max(1, len(out) // 26); print("\n".join(l[:200] for l in out[::step]), flush=True)
def both(b, secs):
    t = time.time()
    while time.time() - t < secs and not all(cs.state(c).get("chapter") == b for c in "AB"): time.sleep(1)
    print("chapters", [cs.state(c).get("chapter") for c in "AB"], "after", round(time.time() - t), "s")
for c, d in zip("AB", (-.4, .4)): lua(c, "return B.god_on()"); lua(c, "return B.warp(%f, %f, %f)" % (P[0] + d, P[1] + .2, P[2]))
time.sleep(9); ride(who, "ToB1F"); both("Chapter2_4", 60); time.sleep(wait)
for c in "AB": print(c, lua(c, CC), lift(c), cs.state(c).get("event"), flush=True)
for c in "AB": rec(c, 60)
ride(up, "To1F"); both("Chapter2_6", 45); time.sleep(8)
for c in "AB": print(c, lua(c, CC), lift(c), cs.state(c).get("chapter"), flush=True)
top = [abs(float(lua(c, CC).split()[1]) + 45.3) < 1 for c in "AB"]; ok = all(top) and all(cs.state(c).get("chapter") == "Chapter2_6" for c in "AB")
print("PASS" if ok else "FAIL", "LIFT_BACK", who, up, "at the top", top)
if not ok: [show(c) for c in "AB"]
print("LIFT_BACK", "1/1" if ok else "0/1")
