"""t_inv_hold.py (dev test, bot B, keys): an inventory the game holds shut is let go after 20 s of plain play.
Playtest 2026-12-05: the friend's knife tutorial lost its crate to the mod (broken by the owner's break, not by the
friend's knife) and held the friend's inventory shut for the rest of the session, and again after every load. The hold
is the player's restraint count (app.PlayerCoreBase restrainInventoryCounter); coop8_items.lua lets go of one that has
lasted 20 s of plain play in the village once the knife is ours.
Keys go only to B's window, only after the owner has been idle (botkeys.py):
  1. B's inventory is held as the tutorial held it (requestForbidOpenInventory) and Tab pressed: it must stay shut;
  2. within 35 s the mod lets go (B's count back at 0, "let go" in B's log);
  3. Tab opens the inventory, Tab closes it.

    python -I t_inv_hold.py [minutes to wait for the owner to be idle, default 20]
"""
import os
import sys
import time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402
import botkeys  # noqa: E402
import start_pair as sp  # noqa: E402

CORE = """
local pm = sdk.get_managed_singleton('app.PropsManager')
local p = pm:get_field('<Player>k__BackingField')
local cs = p:call('get_Components')
local core
for i = 0, cs:call('get_Count') - 1 do
    local c = cs:call('get_Item', i)
    if not core and c:get_type_definition():get_method('get_characterCore') then core = c:call('get_characterCore') end
end
"""
HOLD = CORE + "core:call('requestForbidOpenInventory') return tostring(core:call('get_restrainInventoryCounter'))"
COUNT = CORE + "return tostring(core:call('get_restrainInventoryCounter'))"
FREE = CORE + "for _ = 1, 5 do core:call('requestAcceptOpenInventory') end return tostring(core:call('get_restrainInventoryCounter'))"
SHOWING = "return tostring(sdk.get_managed_singleton('app.GUIManager'):call('isShowingGUIInventory'))"
LOG = "C:/RE8-coop-test/re2_framework_log.txt"


def lua(code):
    ok, r = v8bots.lua("B", code, 15)
    return str(r).strip() if ok else "ERROR " + str(r)


def let_go_lines():
    with open(LOG, "rb") as f:
        data = f.read()
    return data.count(b"held the inventory shut")


def main(minutes):
    if lua("return tostring(coop8_items_inv_hold_due ~= nil and coop8_items_chapter() == 'Chapter2_1')") != "true":
        print("SKIP B has no hold release, or isn't in the village (Chapter2_1)")
        return 2
    if lua(SHOWING) == "true":
        print("SKIP B's inventory is open")
        return 2
    deadline = time.time() + minutes * 60
    try:
        for attempt in range(1, 4):
            while sp.idle_seconds() < sp.IDLE_NEEDED + 3:
                if time.time() > deadline:
                    print("SKIP the owner wasn't idle for %d s within %d min" % (sp.IDLE_NEEDED, minutes))
                    return 2
                time.sleep(5)
            seen0 = let_go_lines()
            t_hold = time.time()
            print("attempt %d: B held, count %s" % (attempt, lua(HOLD)))
            botkeys.send("B", "seq", ["tab", "wait:1.8"], deadline=deadline)
            shut = lua(SHOWING)
            if time.time() - t_hold > 15 or let_go_lines() != seen0:
                print("  the Tab went late (%.0f s after the hold): again" % (time.time() - t_hold))
                lua(FREE)
                if shut == "true":
                    botkeys.send("B", "seq", ["tab", "wait:1.5"], deadline=deadline)
                time.sleep(3)
                continue
            if shut == "true":
                botkeys.send("B", "seq", ["tab", "wait:1.5"], deadline=deadline)
                print("FAIL Tab opened the inventory while the game held it (count %s): the hold isn't what kept it shut"
                      % lua(COUNT))
                return 1
            print("  Tab while held: the inventory stayed shut (as in the friend's game)")
            end = t_hold + 35
            while time.time() < end and lua(COUNT) != "0":
                time.sleep(1)
            count, lines, took = lua(COUNT), let_go_lines() - seen0, time.time() - t_hold
            print("  %.0f s after the hold: count %s, 'let go' lines %d" % (took, count, lines))
            if count != "0" or lines != 1:
                print("FAIL the mod didn't let go of the hold within 35 s")
                return 1
            botkeys.send("B", "seq", ["tab", "wait:2.0"], deadline=deadline)
            opened = lua(SHOWING)
            if opened == "true":
                botkeys.send("B", "seq", ["tab", "wait:1.5"], deadline=deadline)
            if opened != "true":
                print("FAIL Tab didn't open the inventory after the hold was let go")
                return 1
            print("PASS held: Tab refused; let go %.0f s after the hold; then Tab opened the inventory" % took)
            return 0
        print("SKIP the Tab kept going late")
        return 2
    finally:
        lua(FREE)
        print("B's inventory", "open" if lua(SHOWING) == "true" else "closed", "| count", lua(COUNT))


if __name__ == "__main__":
    sys.exit(main(float(sys.argv[1]) if len(sys.argv) > 1 else 20))
