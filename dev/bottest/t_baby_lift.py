"""t_baby_lift.py [sec] (dev only, after baby_chase.sh 1500): House Beneviento's lift with the baby about. A runs into the car alone, B is still in the cellar;
both games' story step, place, event and baby are printed for a while; then B goes into the car. Nobody may be left behind for good."""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from baby_lib import *
FLOW = "return tostring(coop8_story_flows()['c02_3_Main'])..' ev='..tostring(coop8_event_running and coop8_event_running(os.clock()))..' ch='..tostring(coop8_current_chapter and coop8_current_chapter())"
Y = "local p=B.player():call('get_Transform'):call('get_Position') return string.format('%.1f,%.1f,%.1f',p.x,p.y,p.z)"
LIFT = sn("_elev3.lua")
def show(sec, t0=time.time()):
    last = {}; t1 = time.time()
    while time.time() - t1 < sec:
        for c in "AB":
            s = f"{do(c, FLOW)} | {do(c, Y)} | {line(c).split('|')[-1] if has(line(c)) else ' no baby'}"; k = s.split(" ")[0:3], s.split("|")[1].split(",")[1]
            if k != last.get(c): last[c] = k; print(f"{time.time() - t0:5.1f} {c} {s}", flush=True)
        time.sleep(0.4)
    for c in "AB": print("  now", c, do(c, FLOW), do(c, Y), flush=True)
sec = float(sys.argv[1]) if len(sys.argv) > 1 else 30
for c in "AB": print(c, do(c, "EV_DO=nil return 1"), lua(c, LIFT, 10)[1][:300].replace("\n", " "))
print("-- A into the car"); warp("A", -282.0, -22.9, -3.9); show(sec)
