"""t_check_guards.py (dev test, two bots, slot 3 house): the world check waits while a player is near the object it
would fix. The locked one-way-bolt door nearest bot A is picked; B stands 1.5 m from it, A goes back to the house
(followers off). A unlocks and opens the door (the door driver's apply: nothing is sent). B's check must find the
difference and keep it waiting ("near") for 15 s with the door still locked; then B steps 6 m away and the door must
be fixed (unlocked in B) within 10 s.

    python -I t_check_guards.py
"""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from t_snap_split import lua, linked  # noqa: E402
from t_check_fix_stored import HOUSE, PICK_LUA, warp  # noqa: E402

# B: the door's lock and the check's difference for it: "<locked> <wait reason or -> <in diff>"
STATE_LUA = r"""
local d = coop8_world.doors["ID"]
local x = coop8_check.diff["KEY"]
return tostring(d and d.c:call("IsLocked")) .. " " .. tostring(x and x.wait or "-") .. " " .. tostring(x ~= nil)
"""


def main():
    for c in "AB":
        if not linked(c):
            print("SKIP %s doesn't see its friend: start both and link them first" % c)
            return 2
    for c in "AB":
        lua(c, "if BOT_WALK then BOT_WALK.follow2 = false end return 1")
    try:
        return run()
    finally:
        for c in "AB":
            lua(c, "if BOT_WALK then BOT_WALK.follow2 = true end return 1")


def state(door, key):
    return lua("B", STATE_LUA.replace("ID", door).replace("KEY", key)).split()


def run():
    warp("A", *HOUSE)
    warp("B", *HOUSE)
    time.sleep(3)
    r = lua("A", PICK_LUA).split()
    if len(r) != 5:
        print("SKIP no locked door loaded near A (%s): load slot 3" % " ".join(r))
        return 2
    door, key, x, y, z = r[0], r[1], float(r[2]), float(r[3]), float(r[4])
    print("door", door)
    warp("B", x + 1.0, y, z + 1.0)
    time.sleep(2)
    s = state(door, key)
    if not s or s[0] != "true":
        print("SKIP the door isn't loaded and locked in B (%s)" % " ".join(s))
        return 2
    lua("A", 'for _, h in ipairs(coop8_event_handlers) do pcall(h, "door %s 3232296810 1 90.0 90.0 0") end return 1' % door)
    t0, since = time.time(), None
    while time.time() - t0 < 45:
        time.sleep(1)
        s = state(door, key)
        if s[0] != "true":
            print("TCG FAIL B's door was fixed with B's player 1.4 m from it (%s)" % " ".join(s))
            return 1
        if s[1] == "near":
            since = since or time.time()
            if time.time() - since >= 15:
                break
        elif since:
            print("TCG FAIL the wait changed from near to %s with B still at the door" % s[1])
            return 1
    else:
        print("TCG FAIL no 'wait near' for 15 s in 45 s (B: %s)" % " ".join(s))
        return 1
    warp("B", x + 6.0, y, z)
    t1, got = time.time(), None
    while time.time() - t1 < 10:
        time.sleep(0.5)
        s = state(door, key)
        if s[0] == "false":
            got = time.time() - t1
            break
    if got is None:
        print("TCG FAIL waited near, but not fixed 10 s after B left (B: %s)" % " ".join(s))
        return 1
    print("TCG PASS waited near, fixed after (%.0f s after B left; door %s)" % (got, door))
    return 0


if __name__ == "__main__":
    sys.exit(main())
