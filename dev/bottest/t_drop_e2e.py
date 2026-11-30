"""t_drop_e2e.py (dev test, two bots): handgun ammo discarded in B's game is in A's bag a few seconds later, and B hears
that A took it.

    python -I t_drop_e2e.py      (bots A and B linked, in play at slot 3's village start, where the area's enemy-drop
                                  pool has no handgun ammo, so it goes to A's bag)

B's discard is stood in for by an inventory visit (coop8_items_test_inv_open) in which B's smallest handgun-ammo entry is
marked the way the question's Yes marks it, then goes as the inventory closes (Inventory.removeItem).
PASS: within WAIT s A's handgun ammo went up by that entry's count, and B has no drop left waiting for an answer.
"""
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402

WAIT = 12.0
AMMO = 1179972000
TOTAL = ("return sdk.get_managed_singleton('app.InventoryManager'):call('get_activeInventory')"
         ":call('getTotalStackSize', %d, true, false)" % AMMO)
DISCARD = """
local inv = sdk.get_managed_singleton('app.InventoryManager'):call('get_activeInventory')
local items = inv:call('get_items')
local work
for i = 0, items:call('get_Count') - 1 do
    local w = items:call('get_Item', i):call('get_work')
    if w:get_field('ItemID') == %d and (not work or w:get_field('StackSize') < work:get_field('StackSize')) then work = w end
end
if not work then return 'none' end
local n = work:get_field('StackSize')
DE2E = { work = work, n = n }
coop8_items_test_inv_open = true
return n
""" % AMMO
WAITING = "local n = 0 for _ in pairs(coop8_items_drops.out) do n = n + 1 end return n"


def lua(c, code):
    ok, r = v8bots.lua(c, code, 15)
    return str(r) if ok else "ERROR " + str(r)


def main():
    if lua("B", "return tostring(coop8_items_drops ~= nil and coop8_friend_pos ~= nil and coop8_friend_pos() ~= nil)") != "true":
        print("SKIP setup: B has no discard functions or isn't linked to A")
        return 0
    a0 = int(lua("A", TOTAL))
    n = lua("B", DISCARD)
    if not n.isdigit():
        print("SKIP setup: B has no handgun ammo (%s)" % n)
        return 0
    n = int(n)
    time.sleep(0.6)
    lua("B", "DE2E.work:set_field('<isReserveOnRemove>k__BackingField', true) DE2E.work:set_field('IsHidden', true) return 1")
    time.sleep(0.6)
    lua("B", "coop8_items_test_inv_open = false sdk.get_managed_singleton('app.InventoryManager'):call('get_activeInventory'):call('removeItem', DE2E.work, false) return 1")
    time.sleep(1.0)
    lua("B", "coop8_items_test_inv_open = nil return 1")
    end = time.time() + WAIT
    a1, waiting = a0, "?"
    while time.time() < end:
        time.sleep(1.0)
        a1 = int(lua("A", TOTAL))
        waiting = lua("B", WAITING)
        if a1 - a0 == n and waiting == "0":
            break
    ok = a1 - a0 == n and waiting == "0"
    print(("PASS" if ok else "FAIL") + ": B discarded %d handgun ammo -> A's bag %+d (want %+d); B's drops waiting for an answer: %s (want 0)"
          % (n, a1 - a0, n, waiting))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
