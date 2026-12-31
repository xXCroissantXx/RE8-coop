"""step_watch.py <secs> [push] [flow] (dev only): story step, black fade, control and the doll puzzle in both games, a line at each change (push: A's story is sent on once first)"""
import sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
from hwlib import lua, snip
FL = "local s={} for k,v in pairs(coop8_story_flows()) do s[#s+1]=k..'='..v end return table.concat(s,' ')"
if "push" in sys.argv: print("push", lua("A", "local m=sdk.get_managed_singleton('app.LevelFlowManager') return tostring(pcall(m.call,m,'sendNextNode','c10_2_2_Main'))"))
t0, last = time.time(), {}
while time.time() - t0 < float(sys.argv[1]):
    for c in "AB":
        try: r = lua(c, snip("_blk.lua")) + " | " + lua(c, FL) + " | " + lua(c, "DL_PAT='02' " + snip("_dolls.lua"))
        except Exception as e: r = str(e)[:80]
        if r != last.get(c): print(f"{time.time()-t0:5.1f} {c} {r}", flush=True)
        last[c] = r
