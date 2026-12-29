"""lift_second.py <lift x,y,z> <button> [solo] (dev): what happens to the one who rides second: host rides, then the friend steps into the car and presses; place, car and chapter of the friend
for 60 s. solo: the friend rides with nobody having gone before (the control)."""
import sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
import ch_start as cs
from hwlib import lua, snip
P = [float(v) for v in sys.argv[1].split(",")]; button = sys.argv[2]; solo = "solo" in sys.argv
KEY = "PropsElevatorController@%.1f,%.1f,%.1f" % tuple(P)
ME = "local p = B.player() p = p and p:call('get_Transform'):call('get_Position') return p and string.format('%.2f %.2f %.2f', p.x, p.y, p.z) or 'none'"
def lifts(c): return [l.split("|", 1)[1] for l in lua(c, "EV_DO = nil " + snip("_elev3.lua")).splitlines() if l.startswith(KEY)]
def ride(c): print(c, "presses:", lua(c, f'EV_DO = "{KEY}\\t{button}\\tinner" ' + snip("_elev3.lua")), flush=True)
def warp(c, dx): print(c, "warp", lua(c, "return tostring(B.warp(%f, %f, %f))" % (P[0] + dx, P[1] + .2, P[2] + .2)), end=" "); time.sleep(5); print("->", lua(c, ME), lifts(c), flush=True)
host = "A" if lua("A", "return tostring(coop8_join_role())") == "host" else "B"; guest = "AB".replace(host, "")
print("host", host)
for c in "AB": lua(c, "return B.god_on()")
warp(guest, 8 if not solo else .4)
if not solo:
    warp(host, -.4); ride(host); t = time.time()
    while time.time() - t < 40: time.sleep(2)
    print("host now", cs.state(host).get("chapter"), lua(host, ME), lifts(host), flush=True); warp(guest, .4)
ride(guest); t = time.time()
while time.time() - t < 60:
    s = cs.state(guest); print(f"{time.time() - t:4.0f} s {guest}", s.get("chapter"), s.get("play"), "event", s.get("event"), lua(guest, ME), lifts(guest), flush=True); time.sleep(3)
