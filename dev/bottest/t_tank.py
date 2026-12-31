"""t_tank.py [BAB: who strikes, in turn] (dev only; both games at Chris's chapter's start: main_pair.py Chapter3_1): the lycans' tank takes three air strikes (c03_1_Main 510, 530, 560). Each
strike of either player counts once for both, the tank breaks in both games, the story goes on in both, and the other one sees and hears each strike."""
import os, sys, time, subprocess
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from story_run import src, lua
from ff import flows
HERE = os.path.dirname(os.path.abspath(__file__)); WHO = next((a for a in sys.argv[1:] if set(a) <= set("AB")), "BAB"); bad = []
def ok(w, v, more=""): print("PASS" if v else "FAIL", w, more, flush=True); v or bad.append(w)
def do(c, t): o, r = lua(c, t); return r.strip().split("\n")[-1]
def tank(c): return do(c, src("snip/_tankprog.lua"))
def step(c): return int(float((flows(c) or {}).get("c03_1_Main", 0)))
import pb
print(subprocess.run([sys.executable, "-I", "-X", "utf8", os.path.join(HERE, "ff.py"), "c03_1_Main", "450"], capture_output=True, text=True, timeout=200).stdout[-200:])
# (the tank is shown by a walk-in area at 45,-39.6,160, hidden by one at 55.5,-39.7,154: a player's own way there. "behind": B is still before it when A walks into the scene)
BEHIND = "behind" in sys.argv
def way(c, *pts):
    for x, y, z in pts: do(c, f"return B.warp({x},{y},{z})"); time.sleep(1.6)
for c in "AB": pb.load(c); do(c, "B.god_on() PB.fight=false PB.on=false return 1")
for c in "AB":
    way(c, (58.0, -39.5, 153.0), (55.5, -39.5, 154.0))
    if c == "A" or not BEHIND: way(c, (50.0, -39.4, 157.0), (45.0, -39.4, 160.0), (40.0, -39.4, 162.0), (22.3 if c == "A" else 24.5, -41.0, 131.0 if c == "A" else 133.5))
SHOWN = "local s=sdk.call_native_func(sdk.get_native_singleton('via.SceneManager'), sdk.find_type_definition('via.SceneManager'), 'get_CurrentScene') local r='none' for _,c in ipairs(coop8_elements(s:call('findComponents(System.Type)', sdk.typeof('app.PropsConfigure'))) or {}) do pcall(function() local g=c:call('get_GameObject') if g:call('get_Name')=='sm84_168_Tank_00_Break' then r=tostring(g:call('get_UpdateSelf') and g:call('get_DrawSelf')) end end) end return r"
print("tank shown before the scene", [do(c, SHOWN) for c in "AB"], flush=True)
pb.go("A", 16.3, -41.2, 125.6, 0.5); do("A", "PB.on=true return 1"); t0 = time.time(); EV = "return tostring(coop8_event_running(os.clock()))"
while time.time() - t0 < 60 and not (step("A") >= 510 and step("B") >= 510 and do("A", EV) == do("B", EV) == "false"): time.sleep(1)
do("A", "PB.on=false return 1"); time.sleep(3)
print("steps", step("A"), step("B"), "after", round(time.time() - t0), "s", flush=True)
for c in "AB": ok(f"{c} has the tank to shoot at", do(c, SHOWN) == "true", do(c, SHOWN))
ROOM = "local r=sdk.get_managed_singleton('app.EnvSceneManager') local ok,v=pcall(r.call,r,'get_CurrentRoomName') return tostring(ok and v)"
def there(): return all("Tank_00_Break " in tank(c) for c in "AB")
if not there(): print("T-TANK FAIL the tank never loaded here: nothing tested"); sys.exit(1)
for c in "AB": print(c, tank(c), "|", do(c, "MIS_LIST=true " + src("snip/_missile.lua"))[:200])
want = [530, 560, 600]
for i, who in enumerate(WHO):
    o = "AB"[who == "A"]; b0 = int(do(o, "return coop8_blast.boomed"))
    print(f"-- strike {i+1} by {who}:", do(who, "MIS_LIST=nil MIS_AT={-6.7,-20.0,97.2} " + src("snip/_missile.lua")), flush=True)
    time.sleep(3); b1 = int(do(o, "return coop8_blast.boomed")); ok(f"strike {i+1}: {o} saw and heard it", b1 == b0 + 1, f"{b0}->{b1}")
    t0 = time.time()
    while time.time() - t0 < 14 and not (step("A") == step("B") >= want[min(i, 2)]): time.sleep(1)
    a, b = step("A"), step("B"); ok(f"strike {i+1}: the story's at {want[min(i,2)]} in both", a == b == want[min(i, 2)] or (i == 2 and a >= 600 and b >= 600), f"A {a} B {b}")
    for c in "AB": print("  ", c, tank(c))
time.sleep(5); A, B = tank("A"), tank("B")
ok("the tank is broken in both", "sm84_168_Tank_00_Break prog" in A and all("sm84_168_Tank_00_Break " in t and "broken=true" in t for t in (A, B)), f"\n   A {A}\n   B {B}")
print("T-TANK", "PASS" if not bad else "FAIL " + "; ".join(bad))
