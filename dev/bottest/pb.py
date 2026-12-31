"""pb.py (dev only): the player bots from the command line.   pb.py load A | go A x y z [run] | watch A secs | press A X 0.2 | say A"""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from story_run import src, lua
def do(c, code, t=10): return lua(c, code, t)[1].strip()
def load(c): return do(c, src(os.path.join("snip", "player_bot.lua")))
def go(c, x, y, z, r=1.2): return do(c, f"return PB.go({x},{y},{z},{r})")
def say(c): return do(c, "return PB.say()")
def wait(c, sec=60, show=True):
    t0 = time.time()
    while time.time() - t0 < sec:
        s = say(c)
        if show: print(f"{time.time()-t0:5.1f} {s}", flush=True)
        if "res=nil" not in s: return s
        time.sleep(1)
    return "slow " + s
if __name__ == "__main__":
    a = sys.argv[1:]
    if a[0] == "load": print(load(a[1]))
    if a[0] == "go": print(go(a[1], *a[2:5])); print(wait(a[1], float(a[5]) if len(a) > 5 else 40))
    if a[0] == "say": print(say(a[1]))
    if a[0] == "press": print(do(a[1], f"PB.on=true return PB.press('{a[2]}',{a[3] if len(a)>3 else 0.15})"))
    if a[0] == "use":                    # pb.py use A <part of a name> [secs]: goes to the nearest such thing and uses it, as a player
        print(do(a[1], f"for _,t in ipairs(PB.things(60,true)) do if t.name:find('{a[2]}',1,true) then PB.did=nil PB.on=true PB.use(t) return 'goes for '..t.name end end return 'no such thing here'")); t0 = time.time()
        while time.time() - t0 < float(a[3] if len(a) > 3 else 25):
            time.sleep(.7); s = say(a[1]); print(f"{time.time()-t0:5.1f} {s[:190]}", flush=True)
            if "did=nil" not in s: break
