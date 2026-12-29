"""t_lift_area.py <lift x,y,z> <button> <Chapter it goes to> together|after [button back] (dev; both games in the area the lift leaves from, linked: main_pair.py): the village's side areas are
reached by lifts that change the chapter on the way (app.PropsMove.UpdateOuterWall). together: both in the car, the host presses. after: the other one waits outside, then rides alone.
Both must arrive, in the next chapter, at one step, linked, each seen where they are. The lift stays where the ride left it: fresh games for each run."""
import sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
import ch_start as cs, start_pair as sp
from hwlib import lua, snip, check, done, saves
P = [float(v) for v in sys.argv[1].split(",")]; button, to, mode = sys.argv[2:5]; back = sys.argv[5] if len(sys.argv) > 5 else "";
KEY = "PropsElevatorController@%.1f,%.1f,%.1f" % tuple(P)
SEEN = "local f = coop8_ghost_where and coop8_ghost_where() return f and string.format('%.2f %.2f %.2f', f.x, f.y, f.z) or 'nil'"
ME = ("local p = B.player() p = p and p:call('getComponent(System.Type)', sdk.typeof('via.physics.CharacterController')) p = p and p:call('get_Position') "
      "return p and string.format('%.2f %.2f %.2f', p.x, p.y, p.z) or 'none'")      # (their capsule: the transform read while drawing can be an old one, 2026-12-28)
SC = "return tostring(coop8_event_running(os.clock()) and coop8_skip_scene('bot'))"
def lifts(c): return [l for l in lua(c, "EV_DO = nil " + snip("_elev3.lua")).splitlines() if l.startswith(KEY)]
def ride(c): print("  ", c, "presses:", lua(c, f'EV_DO = "{KEY}\\t{button}\\tinner" ' + snip("_elev3.lua")), flush=True)
def arrived(cc, secs, to=to):
    t = time.time(); last = {}
    while time.time() - t < secs:
        for c in "AB":
            lua(c, SC); s = cs.state(c); v = (s.get("chapter"), s.get("play"), round(s.get("y") or 0, 1)); 
            if v[:2] != last.get(c, (0, 0))[:2]: print(f"   {time.time() - t:4.0f} s {c} {v} {lifts(c)[:1]}", flush=True)
            last[c] = v
        if all(last[c][0] == to and last[c][1] for c in cc): return True
        time.sleep(1)
    return False
before = saves(); host = "A" if lua("A", "return tostring(coop8_join_role())") == "host" else "B"; guest = "AB".replace(host, "")
for c in "AB": lua(c, "return B.god_on()")
lua(host, "return B.warp(%f, %f, %f)" % (P[0] - .4, P[1] + .2, P[2])); lua(guest, "return B.warp(%f, %f, %f)" % ((P[0] + .4 if mode == "together" else P[0] + 3.5), P[1] + .2, P[2] + .3)); time.sleep(9)
CAR = [float(v) for v in lifts(host)[0].split("|")[1:4]] if lifts(host) else P      # (in the area it goes to, the car stands at the other end)
if abs(CAR[1] - P[1]) > .5:
    lua(host, "return B.warp(%f, %f, %f)" % (CAR[0] - .4, CAR[1] + .2, CAR[2])); lua(guest, "return B.warp(%f, %f, %f)" % (CAR[0] + (.4 if mode == "together" else 3.5), CAR[1] + .2, CAR[2] + .3)); time.sleep(6)
for c in "AB": print("  ", c, lua(c, ME), lifts(c), flush=True)
if not check("the lift is there in both games", all(lifts(c) for c in "AB")): sys.exit(done("LIFT_AREA"))
ride(host)
if mode == "together": check("both arrive in the next area", arrived("AB", 100))
else:
    check("the host arrives", arrived(host, 100)); print("  ", guest, lua(guest, ME), lifts(guest)); check("the friend's lift stayed for them", any("=InteractCheck~" in l for l in lifts(guest)), lifts(guest))
    lua(guest, "return B.warp(%f, %f, %f)" % (CAR[0] + .4, CAR[1] + .2, CAR[2] + .3)); time.sleep(3); ride(guest); check("the friend, riding alone later, arrives too", arrived(guest, 100))
time.sleep(8); a, b = cs.state("A"), cs.state("B")
check("both in the next area, at the same step", a.get("chapter") == b.get("chapter") == to and a.get("flows") == b.get("flows"), (a.get("chapter"), b.get("chapter"), a.get("flows"), b.get("flows")))
check("still linked", sorted(lua(c, "return tostring(coop8_join_role())") for c in "AB") == ["guest", "host"])
if back:
    lua(host, "return B.warp(%f, %f, %f)" % (lambda c: (c[0] - .4, c[1] + .2, c[2]))([float(v) for v in lifts(host)[0].split("|")[1:4]])); time.sleep(4)
    print("  ", lifts(host)); button = back; ride(host); check("both arrive back where they came from", arrived("AB", 100, "Chapter2_6")); time.sleep(8)
for x, y in ("AB", "BA"):
    q, s = lua(x, ME).split(), lua(y, SEEN).split(); check(f"{y} sees {x} where they are", len(s) == len(q) == 3 and sum((float(q[i]) - float(s[i])) ** 2 for i in range(3)) < .3, (q, s))
q, s = [[float(v) for v in lua(c, ME).split()] for c in "AB"]; check("both came out at the same place", sum((q[i] - s[i]) ** 2 for i in range(3)) < 36, (q, s))
for c, p in (("A", "2"), ("B", "")):
    e = [l[12:200].strip() for l in open(f"C:/RE8-coop-test{p}/re2_framework_log.txt", encoding="utf-8", errors="replace") if "coop8_" in l and "rror" in l and "error=-" not in l]; check(f"no script errors in {c}", not e, e[-2:])
check("saves unchanged", saves() == before)
sys.exit(done("LIFT_AREA"))
