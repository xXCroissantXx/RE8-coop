"""t_check_fix_stored.py (dev test, two bots, slot 3 house): the world check fixes an object the other game hasn't
loaded by writing its stored record, which the game's own load then applies. The locked one-way-bolt door nearest bot A
is picked; A stands at it; B goes far off (followers off) until that door is no longer loaded in B (its record is
stored). A unlocks and opens the door (the door driver's apply: nothing is sent). Within 40 s B's stored record must
say InnerLock 0 and FixedUntilPlayerApproachDoorStateHash 3232296810 (open); then B comes back and the door it loads
must be open.

    python -I t_check_fix_stored.py
"""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from t_snap_split import lua, linked  # noqa: E402

HOUSE = (26.75, -34.33, 92.45)      # slot 3's house: the far point unloads it
FAR = (197.10, -42.2, 204.40)       # (128.83,-35.2,193.98 left the village loaded, 2026-12-07)
OPEN = "3232296810"

# A: the locked inner-lock door nearest our player: "<id> <key> <x> <y> <z>"
PICK_LUA = r"""
local pm = sdk.get_managed_singleton("app.PropsManager")
local me = pm:get_field("<Player>k__BackingField"):call("get_Transform"):call("get_Position")
local best, bd
for id, d in pairs(coop8_world.doors) do
  if d.c:call("IsLocked") and d.c:call("IsInnerLockDoor") and id:find("OneWayLock") then   -- (a bolt: a key door ignores SetInnerLock)
    local p = d.c:call("get_GameObject"):call("get_Transform"):call("get_Position")
    local dd = (p.x - me.x) ^ 2 + (p.z - me.z) ^ 2
    if not bd or dd < bd then bd, best = dd, { id, d.c, p } end
  end
end
if not best then return "none" end
local rec = best[2]:call("GetSaveSection")
return best[1] .. " " .. coop8_check_key(rec:get_field("SaveGuid")) .. string.format(" %.2f %.2f %.2f", best[3].x, best[3].y, best[3].z)
"""

# B: is the door loaded, and its census entry (stored or not, and its state)
SEEN_LUA = r"""
local e = coop8_check.census["KEY"]
return tostring(coop8_world.doors["ID"] ~= nil) .. " " .. tostring(e and e.stored) .. " " .. (e and e.state or "-")
"""


def field(state, name):
    for piece in state.split(";"):
        k, _, v = piece.partition("=")
        if k == name:
            return v
    return None


def warp(c, x, y, z):
    return lua(c, "return tostring(B.warp(%f, %f, %f))" % (x, y, z))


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


def run():
    warp("A", *HOUSE)
    time.sleep(3)
    r = lua("A", PICK_LUA).split()
    if len(r) != 5:
        print("SKIP no locked door loaded near A (%s): load slot 3" % " ".join(r))
        return 2
    door, key, x, y, z = r[0], r[1], float(r[2]), float(r[3]), float(r[4])
    print("door", door)
    warp("A", x + 1.2, y, z + 1.2)
    warp("B", *FAR)
    t0 = time.time()
    seen = None
    while time.time() - t0 < 30:
        time.sleep(1)
        seen = lua("B", SEEN_LUA.replace("KEY", key).replace("ID", door)).split(" ", 2)
        if len(seen) == 3 and seen[0] == "false" and seen[1] == "true":
            break
    else:
        print("SKIP the door didn't become a stored record in B in 30 s (%s)" % " ".join(seen or []))
        return 2
    print("B: door stored, lock/fixed = %s/%s" % (field(seen[2], "InnerLock"), field(seen[2], "FixedUntilPlayerApproachDoorStateHash")))
    lua("A", 'for _, h in ipairs(coop8_event_handlers) do pcall(h, "door %s 3232296810 1 90.0 90.0 0") end return 1' % door)
    t1, got = time.time(), None
    while time.time() - t1 < 40:
        time.sleep(1)
        seen = lua("B", SEEN_LUA.replace("KEY", key).replace("ID", door)).split(" ", 2)
        if len(seen) == 3 and field(seen[2], "InnerLock") == "0" and field(seen[2], "FixedUntilPlayerApproachDoorStateHash") == OPEN:
            got = time.time() - t1
            break
    if got is None:
        print("TCS FAIL B's stored record after 40 s: lock/fixed = %s/%s (want 0/%s)"
              % (field(seen[2], "InnerLock") if len(seen) == 3 else "?",
                 field(seen[2], "FixedUntilPlayerApproachDoorStateHash") if len(seen) == 3 else "?", OPEN))
        return 1
    warp("B", x - 1.2, y, z - 1.2)
    t2, st = time.time(), None
    while time.time() - t2 < 20:
        time.sleep(1)
        st = lua("B", 'local d = coop8_world.doors["%s"] return d and tostring(d.c:get_field("DoorState")) .. " " .. tostring(d.c:call("IsLocked")) or "-"' % door)
        if st != "-":
            time.sleep(1)
            st = lua("B", 'local d = coop8_world.doors["%s"] return d and tostring(d.c:get_field("DoorState")) .. " " .. tostring(d.c:call("IsLocked")) or "-"' % door)
            break
    if not st or st.split()[0] not in (OPEN, "887278378", "396010129") or not st.endswith("false"):
        print("TCS FAIL stored record fixed in %.0f s, but the door B loaded: state/locked %s (want open, unlocked)" % (got, st))
        return 1
    print("TCS PASS stored then loaded open (record fixed in %.0f s; door %s)" % (got, door))
    return 0


if __name__ == "__main__":
    sys.exit(main())
