"""lift_play.py (dev only, after baby_chase.sh 1500): the baby by B, hidden in the laboratory; A at the lift: takes / puts in the fuse, calls it, rides up. Then B comes after."""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from baby_lib import *
import pb
FLOW = "return tostring(coop8_story_flows()['c02_3_Main'])..' ev='..tostring(coop8_event_running and coop8_event_running(os.clock()))"
def st(): 
    for c in "AB": print("   ", c, do(c, FLOW), line(c), flush=True)
def use(c, name, sec=22):
    r = do(c, f"for _,t in ipairs(PB.things(60,true)) do if t.name:find('{name}',1,true) then PB.did=nil PB.on=true PB.fight=false PB.use(t) return 'goes for '..t.name end end return 'no such thing here'")
    t0 = time.time()
    while "goes" in r and time.time() - t0 < sec:
        time.sleep(.5); s = pb.say(c)
        if "did=nil" not in s: break
    print(c, name, r, "|", s[:150] if "goes" in r else "", flush=True)
def near(c, r=9): print(c, "sees:", do(c, f"local o={{}} for _,t in ipairs(PB.things({r})) do o[#o+1]=string.format('%.1f %s',t.d,t.name) end return table.concat(o,' ; ')"), flush=True)
if __name__ == "__main__":
    for c in "AB": pb.load(c); free(c)
    if sys.argv[1] != "go":
        print("B hidden", locker_lab("B")); put(-303.4, -23.0, 10.5); warp("A", -285.5, -22.9, -4.6); time.sleep(1)
    st(); near("A")
    for n in [x for x in sys.argv[1:] if x != "go"]:
        use("A", n); time.sleep(1.5); near("A"); st()
