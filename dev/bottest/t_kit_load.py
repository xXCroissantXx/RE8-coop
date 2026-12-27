"""t_kit_load.py (dev test, bot A): our Lei, weapon upgrades and weapons come back after a load we choose (coop8_kit.lua).
With the record held (coop8_kit_test_hold), A's record gets its Lei + 500, its LEMI's first upgrade level 1, and a
GM 79 (a weapon lying in slot 3's area that A doesn't own); A's inventory gets the same Lei and level. Then A loads its
save (load_slot.py A 3 tps: the menu's Load Game, SceneTransitionManager.requestLoadGameJump), which has neither.
PASS: in play again, A has the recorded Lei, the LEMI at level 1 and the GM 79. Then A is put back as before: the record
emptied and the save loaded again (its own Lei, level and weapons; a GM 79 added this way didn't leave with
Inventory.removeItem), so the record starts again from the save.

    python -I t_kit_load.py
"""
import os, subprocess, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402

LEMI, GM79 = 97158149, 2576167331
COMMON = """
local im = sdk.get_managed_singleton('app.InventoryManager')
local inv = im:call('get_activeInventory')
local function item(id)
    local items = inv:call('get_items')
    for i = 0, items:call('get_Count') - 1 do
        local it = items:call('get_Item', i)
        local w = it:call('get_work')
        if w and w:get_field('ItemID') == id then return it, w end
    end
end
local function level(id)
    local it, w = item(id)
    if not w then return -1 end
    return w:get_field('CustomParameterWorks'):call('get_Item', 0):get_field('CustomizedLevel')
end
local function set_level(id, v)
    local it, w = item(id)
    w:get_field('CustomParameterWorks'):call('get_Item', 0):set_field('CustomizedLevel', v)
    pcall(it.call, it, 'makeCustomParameter')
    pcall(im.call, im, 'applyCustomizeParameter')
end
"""


def lua(code):
    ok, r = v8bots.lua("A", COMMON + code, 15)
    return str(r) if ok else "ERROR " + str(r)


def main():
    if lua("return tostring(coop8_kit_state ~= nil and coop8_kit_state().applied)") != "true":
        print("SKIP setup: A has no kit or its record isn't following yet")
        return 0
    m0, l0 = (int(x) for x in lua("return inv:call('getMoney') .. ' ' .. level(%d)" % LEMI).split())
    if lua("return tostring(item(%d) ~= nil)" % GM79) == "true":
        print("SKIP setup: A already has a GM 79")
        return 0
    print(lua("""coop8_kit_test_hold = true
local st = coop8_kit_state()
local sec = st.rec[st.inv]
sec.money = %d
sec.weapons[%d].levels[1] = 1
sec.weapons[%d] = { levels = { 0, 0, 0, 0 }, parts = {}, perf = false, att = false }
fs.write(coop8_kit_own_file(), coop8_kit_serialize(st.rec))
inv:call('setMoney', %d)
set_level(%d, 1)
return 'record set: ' .. inv:call('getMoney') .. ' Lei, LEMI level ' .. level(%d)""" % (m0 + 500, LEMI, GM79, m0 + 500, LEMI, LEMI)))
    puts0 = lua("return coop8_kit_state().puts")
    r = subprocess.run([sys.executable, "-I", os.path.join(HERE, "load_slot.py"), "A", "3", "tps"], capture_output=True, text=True)
    print((r.stdout.strip().splitlines() or ["?"])[-1])
    res = "?"
    for _ in range(30):
        time.sleep(1)
        res = lua("local s = coop8_kit_state() return inv:call('getMoney') .. ' ' .. level(%d) .. ' ' .. tostring(item(%d) ~= nil) .. ' ' .. s.puts .. ' ' .. tostring(s.applied)" % (LEMI, GM79))
        f = res.split()
        if len(f) == 5 and f[4] == "true" and f[3] != puts0:
            break
    f = res.split()
    ok = len(f) == 5 and f[0] == str(m0 + 500) and f[1] == "1" and f[2] == "true" and f[3] != puts0
    print(("PASS" if ok else "FAIL") + ": after A's load: %s Lei (want %d), LEMI level %s (want 1), GM 79 there: %s (want true), record put back %s time(s) more"
          % (f[0] if f else "?", m0 + 500, f[1] if len(f) > 1 else "?", f[2] if len(f) > 2 else "?", int(f[3]) - int(puts0) if len(f) > 3 and f[3].isdigit() and puts0.isdigit() else "?"))
    print(lua("coop8_kit_test_hold = true coop8_kit.rec = {} fs.write(coop8_kit_own_file(), '') return 'record emptied'"))
    subprocess.run([sys.executable, "-I", os.path.join(HERE, "load_slot.py"), "A", "3", "tps"], capture_output=True, text=True)
    time.sleep(1)
    print(lua("coop8_kit_test_hold = nil return 'record follows again'"))
    time.sleep(4)
    print(lua("local s = coop8_kit_state() local sec = s.rec[s.inv] return 'after: ' .. inv:call('getMoney') .. ' Lei, LEMI level ' .. level(%d) .. ', GM 79 there: ' .. tostring(item(%d) ~= nil) .. ', record ' .. tostring(sec and sec.money) .. ' Lei'" % (LEMI, GM79)))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
