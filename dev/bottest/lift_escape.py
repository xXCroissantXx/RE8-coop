"""lift_escape.py (dev only, after baby_chase.sh 1500): House Beneviento's way out, played by two bots with real presses. The baby by B, who hides in the laboratory. A puts the fuse
in (picked in the game's own item screen), waits for the car, steps in, presses the button, rides up. Then B leaves the cabinet and comes after in their own car.
Before 2026-12-29 B's car never came down (the friend's "button off" cut B's own press short)."""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lift_play import *
ELV = "local c for _,x in pairs((function() local o={} local s=sdk.call_native_func(sdk.get_native_singleton('via.SceneManager'), sdk.find_type_definition('via.SceneManager'), 'get_CurrentScene') for _,x in ipairs(coop8_elements(s:call('findComponents(System.Type)', sdk.typeof('app.PropsElevatorControllerParam'))) or {}) do o[#o+1]=x end return o end)()) do c=x end return string.format('%.2f', c:get_field('ElvGameObject'):call('get_Transform'):call('get_Position').y)"
KEY = "coop8_bag_jobs.slot_test = function() coop8_bag_jobs.slot_test = nil sdk.get_managed_singleton('app.InventoryManager'):call('createAndAddItem', 709500517, 1, 0, 0) end return 1"
bad = []
def check(what, ok, more=""):
    print(("PASS " if ok else "FAIL ") + what, more, flush=True)
    if not ok: bad.append(what)
    return ok
def car(c):
    try: return float(do(c, ELV))
    except ValueError: return None
def wait(f, sec, every=.7):
    t0 = time.time()
    while time.time() - t0 < sec:
        if f(): return True
        time.sleep(every)
    return False
def y(c):
    v = do(c, "local p=B.player():call('get_Transform'):call('get_Position') return string.format('%.2f',p.y)")
    try: return float(v)
    except ValueError: return None
def step(c): return do(c, FLOW)
def go(c, x, yy, z, sec=20):
    do(c, f"PB.did=nil PB.res=nil PB.on=true PB.go({x},{yy},{z},0.5) return 1"); t0 = time.time(); s = ""
    while time.time() - t0 < sec:
        time.sleep(.5); s = pb.say(c)
        if "res=there" in s or "res=no way" in s or "res=stuck" in s: break
    print("  ", c, "goes", (x, yy, z), s[:120], flush=True); return "res=there" in s
def wedged(c):
    """not in the car: what's round the player, the lift's doors, a picture; then every direction pushed"""
    print("   WEDGE", c, do(c, open("snip/_wedge.lua", encoding="utf-8").read())[:700], flush=True)
    os.system(f'python -I winshot.py {c} results/baby/wedge_{c}_{int(time.time())}.png 0.5'); do(c, "PB.stop() PB.using=nil PB.on=true return PB.wriggle()"); time.sleep(9.5)
    print("   WEDGE", c, do(c, "local w=PB.wr return 'free='..tostring(w and w.free)..' '..PB.say()")[:200], do(c, open("snip/_wedge.lua", encoding="utf-8").read())[:300], flush=True)
def ride(c):
    ok = go(c, -282.1, -23.0, -3.2, 30)
    if not ok: wedged(c); ok = go(c, -282.1, -23.0, -3.2, 30)
    t0 = time.time(); there = lambda: do(c, "for _,t in ipairs(PB.things(5)) do if t.name:find('SwitchPush_1F',1,true) then return 'on' end end return 'off'") == "on"
    on = wait(there, 12, .3); print(f"   {c}'s up button is on after {time.time()-t0:.1f} s: {on}", flush=True)
    if not on: print(do(c, open("snip/_elv.lua", encoding="utf-8").read()), flush=True)
    use(c, "SwitchPush_1F", 20)
    return check(f"{c} rides up", wait(lambda: (y(c) or -99) > -19.5, 40), f"y {y(c)} car {car(c)} {step(c)}")
if __name__ == "__main__":
    for c in "AB": pb.load(c); free(c)
    print("B hidden", locker_lab("B")); put(-303.4, -23.0, 10.5); warp("A", -285.5, -22.9, -4.6); time.sleep(1); do("A", KEY); time.sleep(1.5); st()
    use("A", "FuseSet"); time.sleep(4); near("A", 5)
    down = {c: wait(lambda: abs((car(c) or 0) + 23) < .1, 25) for c in "AB"}
    check("the car comes down in A's game", down["A"], car("A")); check("the car comes down in B's game", down["B"], car("B"))
    ride("A"); time.sleep(3); st()
    use("A", "nothing", 1)
    warp("B", -285.5, -22.9, -4.6) if "far" not in sys.argv else None
    time.sleep(1.5); near("B", 6); print("   B's car", car("B"), step("B"), flush=True)
    use("B", "PushB1", 40); time.sleep(2);      # (its doors have shut meanwhile: called again, as anybody would)
    wait(lambda: abs((car("B") or 0) + 23) < .1, 20)
    ride("B"); time.sleep(3); st()
    for c in "AB": check(f"{c} is out", (y(c) or -99) > -19.5, step(c))
    print("T-ESCAPE", "PASS" if not bad else "FAIL " + "; ".join(bad))
