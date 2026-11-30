"""t_give_e2e.py (dev test, two bots): "Give an item" (coop8_items.lua, 2026-11-30) from B to A, as the menu's line does
it (coop8_items_give).

    python -I t_give_e2e.py      (bots A and B linked, in play at slot 3)

G1 B gives 5 handgun ammo: within WAIT s B has 5 fewer, A 5 more, and B has no give left waiting for an answer.
G2 A's bag full (coop8_items_test_full on A): B gives 2 herbs; they leave B's bag, A sends them back, and within WAIT s
   B has its herbs again, A no more than before, nothing left waiting.
Then A's 5 bullets go back to B the same way (the bots' bags as they were).
"""
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402

WAIT = 15.0
AMMO, HERB = 1179972000, 1166469749
TOTAL = ("return sdk.get_managed_singleton('app.InventoryManager'):call('get_activeInventory')"
         ":call('getTotalStackSize', %d, true, false)")
WAITING = "local n = 0 for _ in pairs(coop8_items_drops.out) do n = n + 1 end return n"


def lua(c, code):
    ok, r = v8bots.lua(c, code, 15)
    return str(r) if ok else "ERROR " + str(r)


def total(c, item):
    r = lua(c, TOTAL % item)
    return int(r) if r.lstrip("-").isdigit() else -1


def give(c, item, n):
    return lua(c, "return tostring(coop8_items_give(%d, %d))" % (item, n))


def wait_for(cond):
    end = time.time() + WAIT
    while time.time() < end:
        time.sleep(1.0)
        if cond():
            return True
    return cond()


def main():
    for c in ("A", "B"):
        if lua(c, "return tostring(coop8_items_give ~= nil and coop8_friend_pos ~= nil and coop8_friend_pos() ~= nil)") != "true":
            print("SKIP setup: %s has no give functions or isn't linked" % c)
            return 0
    rows = []
    a0, b0 = total("A", AMMO), total("B", AMMO)
    if b0 < 5:
        print("SKIP setup: B has %d handgun ammo (5 needed)" % b0)
        return 0
    print("G1 asked: %s" % give("B", AMMO, 5))
    ok = wait_for(lambda: total("A", AMMO) - a0 == 5 and b0 - total("B", AMMO) == 5 and lua("B", WAITING) == "0")
    a1, b1 = total("A", AMMO), total("B", AMMO)
    rows.append(ok)
    print(("PASS" if ok else "FAIL") + " G1: B gave 5 handgun ammo: B %d -> %d, A %d -> %d, waiting %s" % (b0, b1, a0, a1, lua("B", WAITING)))
    h_a0, h_b0 = total("A", HERB), total("B", HERB)
    if h_b0 < 2:
        print("SKIP G2: B has %d herbs (2 needed)" % h_b0)
    else:
        lua("A", "coop8_items_test_full = true return 1")
        gave0 = lua("B", "return coop8_items.gave or 0")
        print("G2 asked: %s" % give("B", HERB, 2))
        # (the round trip can be over between two looks: that they left is B's count of gives sent)
        left = wait_for(lambda: lua("B", "return coop8_items.gave or 0") != gave0)
        back = wait_for(lambda: total("B", HERB) == h_b0 and lua("B", WAITING) == "0")
        lua("A", "coop8_items_test_full = nil return 1")
        ok = left and back and total("A", HERB) == h_a0
        rows.append(ok)
        print(("PASS" if ok else "FAIL") + " G2: A's bag full: B's 2 herbs left (%s) and came back (%s): B %d, A %d -> %d"
              % (left, back, total("B", HERB), h_a0, total("A", HERB)))
    if a1 - a0 == 5:
        give("A", AMMO, 5)
        wait_for(lambda: total("B", AMMO) == b0 and lua("A", WAITING) == "0")
        print("bags put back: B %d handgun ammo (was %d), A %d (was %d)" % (total("B", AMMO), b0, total("A", AMMO), a0))
    print("GIVE %d/%d" % (sum(rows), len(rows)))
    return 0 if all(rows) else 1


if __name__ == "__main__":
    sys.exit(main())
