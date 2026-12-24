"""t_mold.py (dev test, two linked games: main_pair.py Chapter2_5 -242.8 -110.4 211.0 first): the factory's molding machine, once by each player:
the mold goes in, both machines make it, one takes it: it's in both bags once, and both machines are free for the next.
    python -I t_mold.py"""
import sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
sys.argv = [sys.argv[0], "^sm80_060_MoldingMachine", "-242.8", "-110.4", "211.0", "room=^st15_061", "on", "node=InteractCheck", "lib"]
import t_slot as t  # noqa: E402
from t_slot import lua, check, until, keys, slots, ROWS  # noqa: E402
SC = 'local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene") '
NEAR = SC + '''for _,x in ipairs(coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof("app.InteractItemGet")))) do local ok,r=pcall(function()
 local p=x:call("get_GameObject"):call("get_Transform"):call("get_Position") if (p.x+242.5)^2+(p.y+108.4)^2+(p.z-209.5)^2<1 and x:call("get_GameObject"):call("get_Draw") then %s end end) if ok and r then return r end end return "none"'''
THERE = NEAR % 'return "there"'
PICK = NEAR % 'return "picked "..tostring(pcall(x.call,x,"SetForceInteract",B.player()))'
sid = list(slots("A")[0])[0]
state = lambda c: (slots(c)[0].get(sid) or {}).get("state")
products = set()
for who, mold in (("A", "1911895058"), ("B", "1629499072")):
    o = "B" if who == "A" else "A"
    lua(who, f"coop8_bag_jobs.slot_test = function() coop8_bag_jobs.slot_test = nil sdk.get_managed_singleton('app.InventoryManager'):call('createAndAddItem', {mold}, 1, 0, 0) end return 1")
    until(lambda: all(mold in keys(c) for c in "AB"), 14)
    before = {c: set(keys(c)) for c in "AB"}
    slots(who, press=slots(who)[0][sid]["id"])
    opened = until(lambda: lua(who, t.GUI) == "true", 8)
    if not check(f"{who} can use the machine: their bag opened", opened, state(who)):
        continue
    time.sleep(.9)
    for _ in range(keys(who).index(mold)):
        lua(who, "return tostring(vpress('LeftDown', 3))"); time.sleep(.45)
    lua(who, "return tostring(vpress('Decide', 4))")
    check("the mold is out of both bags", until(lambda: not any(mold in keys(c) for c in "AB"), 10), {c: keys(c) for c in "AB"})
    made = until(lambda: all(lua(c, THERE) == "there" for c in "AB"), 32)
    check("the part lies in both machines", made, {c: (state(c), lua(c, THERE)) for c in "AB"})
    print("  ", o if made else who, lua(o if made else who, PICK))      # (the other one takes it: their machine made it too)
    for _ in range(6):                 # (its close-up)
        time.sleep(1.5); [lua(c, "return tostring(vpress('Decide', 4))") for c in "AB" if lua(c, t.GUI) == "true"]
    new = lambda c: [k for k in keys(c) if k not in before[c] and k != mold]
    check("it is in both bags, once", until(lambda: len(new("A")) == 1 and new("A") == new("B"), 12), {c: new(c) for c in "AB"})
    check("and gone from both machines", until(lambda: all(lua(c, THERE) == "none" for c in "AB"), 8), {c: lua(c, THERE) for c in "AB"})
    check("both machines are free again", until(lambda: all(state(c) == "InteractCheck" for c in "AB"), 12), {c: state(c) for c in "AB"})
print("MOLD", f"{sum(ROWS)}/{len(ROWS)}")
