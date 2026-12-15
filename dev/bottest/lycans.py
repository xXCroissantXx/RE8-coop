"""lycans.py (dev): lycans for a two-bot test from a save made after the barn fight (2026-12-15: the checkpoint moved on).
Switches the village's lycan pool on in both bots, stands A in the barn yard and B 20 m off, and has A's game bring out
the seven that wait for the way back (R_*). lycans.up(lua) -> how many both games have out.
"""
import os, time
HERE = os.path.dirname(os.path.abspath(__file__))
QUIET = "if BOT_WALK then BOT_WALK.follow2 = false end if BOT_FIGHT then BOT_FIGHT.on = false end coop8_enemies.friend_done = {} "
LIVE = "local o = {} for id, e in pairs(coop8_enemies.tracked) do local ok, p = pcall(function() return e.go:call('get_Transform'):call('get_Position') end) if ok and p and not e.dead and p.y > -90 and id:find('em1240', 1, true) then o[#o + 1] = id end end table.sort(o) return table.concat(o, ' ')"


def snip(name):
    return open(os.path.join(HERE, "snip", name), encoding="utf-8").read()


def both(lua):
    b = set(lua("B", LIVE).split())
    return [i for i in lua("A", LIVE).split() if i in b]


def up(lua, want=3):
    for _ in range(60):        # (a joining game's spawns aren't sent: coop8_join.lua)
        if all(lua(c, "return tostring(coop8_join_role and coop8_join_role())") != "joiner" for c in "AB"):
            break
        time.sleep(1)
    for c in "AB":
        print(c, "pool:", lua(c, snip("lyc_pool.lua")), lua(c, QUIET + "return B.god_on()"))
    time.sleep(3)
    print("A", lua("A", "return B.warp(-30.0, -45.0, 160.0)")[:40], "| B", lua("B", "return B.warp(-10.0, -44.8, 160.0)")[:40])
    time.sleep(3)
    ids = both(lua)
    if len(ids) < want:
        print("A", lua("A", snip("lyc_out.lua")))
    for _ in range(20):
        time.sleep(1)
        ids = both(lua)
        if len(ids) >= want:
            break
    lua("B", "return B.warp(-10.0, -44.8, 160.0)")
    time.sleep(2)
    print("lycans out in both games:", len(ids))
    return ids
