"""t_discard_ui.py (dev test, two bots): handgun ammo discarded with the REAL inventory in bot B's game goes to A's bag.
Keys go only to B's window, only after the owner has been idle (botkeys.py): Tab opens the inventory, the arrow keys put
the cursor on B's smallest handgun-ammo stack, Enter opens its context menu (Examine, Discard), Down + Enter picks
Discard, Up + Enter answers the question "Discard item?" Yes (No is the one highlighted), Tab closes the inventory
(the game removes the stack then). Found by hand on bot B 2026-11-30.

    python -I t_discard_ui.py [minutes to wait for the owner to be idle, default 20]

PASS: within 6 s of closing, B sent exactly one "idrop ... 1179972000 <the stack's count> ..." and A's handgun ammo went
up by that count (the village start's drop pool has no handgun ammo: it goes to the bag).
"""
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402
import botkeys  # noqa: E402

AMMO = 1179972000
COLS = 9                       # the inventory grid's columns (Inventory countOfColumn, bot B)
TOTAL = ("return sdk.get_managed_singleton('app.InventoryManager'):call('get_activeInventory')"
         ":call('getTotalStackSize', %d, true, false)" % AMMO)
SETUP = """
DUI = {}
DUI_ORIG = DUI_ORIG or coop8_send_event
coop8_send_event = function(t) if type(t) == 'string' and t:find('^idrop ') then DUI[#DUI + 1] = t end return DUI_ORIG(t) end
return 'capture on'
"""
RESTORE = """
if DUI_ORIG then coop8_send_event = DUI_ORIG DUI_ORIG = nil end
return 'restored'
"""
WHERE = """
local sc = sdk.call_native_func(sdk.get_native_singleton('via.SceneManager'), sdk.find_type_definition('via.SceneManager'), 'get_CurrentScene')
local arr = sc:call('findComponents(System.Type)', sdk.typeof('app.GUIInventory'))
local gui = arr and arr:get_elements()[1]
if not gui then return 'closed' end
local cur = gui:get_field('<cursor>k__BackingField'):get_field('<slotNo>k__BackingField')
local inv = sdk.get_managed_singleton('app.InventoryManager'):call('get_activeInventory')
local items = inv:call('get_items')
local slot, n
for i = 0, items:call('get_Count') - 1 do
    local w = items:call('get_Item', i):call('get_work')
    if w:get_field('ItemID') == %d and (not n or w:get_field('StackSize') < n) then slot, n = w:get_field('SlotNo'), w:get_field('StackSize') end
end
return string.format('%%d %%d %%d', cur, slot or -1, n or 0)
""" % AMMO


def lua(c, code):
    ok, r = v8bots.lua(c, code, 15)
    return str(r) if ok else "ERROR " + str(r)


def keys(seq, deadline):
    botkeys.send("B", "seq", seq, deadline=deadline)


def main(minutes):
    if lua("B", "return tostring(coop8_items_drops ~= nil and coop8_friend_pos ~= nil and coop8_friend_pos() ~= nil)") != "true":
        print("SKIP setup: B has no drop code or isn't linked to A")
        return 0
    deadline = time.time() + minutes * 60
    a0 = int(lua("A", TOTAL))
    print(lua("B", SETUP))
    try:
        keys(["tab", "wait:2.5"], deadline)
        where = lua("B", WHERE)
        if where == "closed":
            print("FAIL: Tab didn't open the inventory")
            return 1
        cur, slot, n = (int(v) for v in where.split())
        if slot < 0:
            print("SKIP setup: no handgun ammo in B's bag")
            keys(["tab", "wait:1.5"], deadline)
            return 0
        for _ in range(12):                      # the cursor onto the stack, one step at a time
            if cur == slot:
                break
            cr, cc, sr, scol = cur // COLS, cur % COLS, slot // COLS, slot % COLS
            step = "down" if sr > cr else "up" if sr < cr else "right" if scol > cc else "left"
            keys([step, "wait:0.6"], deadline)
            cur = int(lua("B", WHERE).split()[0])
        if cur != slot:
            print("FAIL: the cursor didn't reach the stack (cursor %d, stack %d)" % (cur, slot))
            keys(["tab", "wait:1.5"], deadline)
            return 1
        keys(["enter", "wait:1.0", "down", "wait:0.6", "enter", "wait:1.2", "up", "wait:0.6", "enter", "wait:1.2", "tab", "wait:1.5"],
             deadline)
        end = time.time() + 6.0
        sent, a1 = "", a0
        while time.time() < end:
            time.sleep(1.0)
            sent = lua("B", "return #DUI .. '|' .. table.concat(DUI, ' / ')")
            a1 = int(lua("A", TOTAL))
            if a1 - a0 == n:
                break
        count, _, lines = sent.partition("|")
        ok = count == "1" and (" %d %d " % (AMMO, n)) in lines and a1 - a0 == n
        print(("PASS" if ok else "FAIL") + ": B discarded its %d handgun ammo with the real inventory; sent %s: %s; A's bag %+d (want %+d)"
              % (n, count, lines, a1 - a0, n))
        return 0 if ok else 1
    finally:
        if lua("B", WHERE) != "closed":
            keys(["tab", "wait:1.5"], time.time() + 600)
        print(lua("B", RESTORE))


if __name__ == "__main__":
    sys.exit(main(float(sys.argv[1]) if len(sys.argv) > 1 else 20.0))
