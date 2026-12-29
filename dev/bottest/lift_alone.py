"""lift_alone.py <lift x,y,z> <button> (dev): one game with its link to the friend off (their body gone): does the lift go for a player alone?"""
import sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
import ch_start as cs
from hwlib import lua, snip
P = sys.argv[1]; KEY = "PropsElevatorController@%.1f,%.1f,%.1f" % tuple(float(v) for v in P.split(",")); L = lambda c: [l.split("|", 1)[1] for l in lua(c, "EV_DO = nil " + snip("_elev3.lua")).splitlines() if l.startswith(KEY)]
for c in "AB": lua(c, "return B.god_on()")
if "linked" not in sys.argv: lua("A", "LA_send = LA_send or coop8_send_event coop8_send_event = function() end LA_ev = LA_ev or coop8_event_handlers coop8_event_handlers = {} return 1")      # (deaf and dumb for this run: a throw-away game)
car = [float(v) for v in L("A")[0].split("|")[:3]]; lua("A", "return B.warp(%f, %f, %f)" % (car[0] - .4, car[1] + .2, car[2])); lua("B", "return B.warp(%f, %f, %f)" % (car[0] + .4, car[1] + .2, car[2])); time.sleep(6)
print("A before", L("A"), "B", L("B"))
print(lua("A", f'EV_DO = "{KEY}\\t{sys.argv[2]}\\tinner" ' + snip("_elev3.lua")))
for w in [0, 0, 0, 0, 1, 1, 2, 4, 6, 8]: time.sleep(w); print("A", L("A"), cs.state("A").get("chapter"), "| B", L("B"), flush=True)
