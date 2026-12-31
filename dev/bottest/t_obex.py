"""t_obex.py [who] (dev only, Chapter2_1, two fresh games linked): a gate there twice (before / after a story step, one switched off), unlocked by one player's bot: its bar comes off in both games"""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import pb
from story_run import src, lua
do = lambda c, t: lua(c, t)[1].strip()
bar = lambda c: do(c, "OB=nil " + src("snip/_obex_do.lua")); who = sys.argv[1] if len(sys.argv) > 1 else "A"
for c, dx in (("A", 0), ("B", 3)): pb.load(c); do(c, f"PB.on=false return B.warp({8.0 + dx},-41.2,123.9)")
time.sleep(8); print("start", bar("A"), "|", bar("B"), flush=True)
print(do(who, "PB.fight=false for _,t in ipairs(PB.things(8,true)) do if t.name:find('InteractRelease',1,true) then PB.did=nil PB.on=true PB.use(t) return 'goes for '..t.name end end return 'none here'"))
last = None
for i in range(24):
    time.sleep(1); n = (bar("A"), bar("B"))
    if n != last: print(i, n, flush=True); last = n
do(who, "PB.on=false return 1"); time.sleep(3); a, b = bar("A"), bar("B")
print("T-OBEX", "PASS" if "logic Open" in a and "logic Open" in b else "FAIL", a, "|", b)
