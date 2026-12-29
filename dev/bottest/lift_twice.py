"""lift_twice.py <lift x,y,z> <button> [solo] (dev): the friend stands in the lift's car, steps out, the host rides away, the friend steps in again and presses: recorded frame by frame"""
import sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
import ch_start as cs
from hwlib import lua, snip
P = [float(v) for v in sys.argv[1].split(",")]; button = sys.argv[2]; KEY = "PropsElevatorController@%.1f,%.1f,%.1f" % tuple(P)
def ride(c): print(c, "presses:", lua(c, f'EV_DO = "{KEY}\\t{button}\\tinner" ' + snip("_elev3.lua")), flush=True)
def warp(c, dx, dz=.2): lua(c, "return tostring(B.warp(%f, %f, %f))" % (P[0] + dx, P[1] + .2, P[2] + dz))
host = "A" if lua("A", "return tostring(coop8_join_role())") == "host" else "B"; guest = "AB".replace(host, "")
for c in "AB":
    if "second" + c in sys.argv: host, guest = "AB".replace(c, ""), c
print("role of the second:", lua(guest, "return tostring(coop8_join_role())")); print("rides first", host, "second", guest)
for c in "AB": lua(c, "return B.god_on()")
warp(guest, 0, 0); time.sleep(8); warp(guest, 3.5, .3)
if "solo" not in sys.argv:
    warp(host, -.4, 0); time.sleep(9); ride(host); t = time.time()
    while time.time() - t < 40 and cs.state(host).get("chapter") in (None, "Chapter2_6"): time.sleep(1)
    print("host is in", cs.state(host).get("chapter"))
else: time.sleep(9)
print(lua(guest, f"REC_X = {P[0]} REC_ON = 40 " + snip("_rec_lift.lua")))
time.sleep(1); warp(guest, .4, .3); time.sleep(3); ride(guest); time.sleep(25)
out = lua(guest, "REC_READ = true " + snip("_rec_lift.lua")).splitlines(); print(len(out), "changes"); print("\n".join(l[:230] for l in out[:26] + ["..."] + out[-8:]))
