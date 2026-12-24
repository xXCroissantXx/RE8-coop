"""t_miranda_end.py (dev test, two bots, fresh games): Miranda's last scene (c32e390, one player's) in co-op. The shot missed: that player
goes down, the friend gets them up, and the fight can still be won; the shot made: the story goes on in both.
    python -I t_miranda_end.py [miss] [hit]   (default both)"""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from t_boss import *  # noqa: F401,F403
from t_phases import look, strike
from hwlib import snip
import winshot
ID, FLOW, WIN = "c03_2_EnemySet_Miranda/em1320_SpawnInfo", "c03_2_Main", snip("_grapple_win.lua")
PARTS = sys.argv[1:] or ["miss", "hit"]
AT = "local f=coop8_story_flows() return tostring(f.c03_2_Main)..' event '..tostring(coop8_event_running(os.clock()))..' '..table.concat(coop8_running_scene_names(),',')"
HERE_P = "local p=B.player():call('get_Transform'):call('get_Position') return string.format('%.2f,%.2f,%.2f',p.x,p.y,p.z)"
LAST = """local sc = sdk.call_native_func(sdk.get_native_singleton('via.SceneManager'), sdk.find_type_definition('via.SceneManager'), 'get_CurrentScene')
for _, c in ipairs(coop8_elements(sc:call('findComponents(System.Type)', sdk.typeof('via.behaviortree.BehaviorTree')))) do
if c:call('get_GameObject'):call('get_Name') == 'c32e390' then local n = c:call('getCurrentNodeName', 0) if n and n ~= '' then return n end end end return 'none'"""
STATE = "return tostring(coop8_revive.downed)..' friend '..tostring(coop8_revive.friend_down)..' over '..tostring(B.game_over())"
t00 = time.time()
def say(*a): print("  %5.0f s" % (time.time() - t00), *a, flush=True)


def last_scene(who, secs=60):
    """hits from one player till the last scene runs in a game -> that game"""
    t = time.time(); k = 0
    while time.time() - t < secs:
        for c in "AB":
            n = lua(c, LAST)
            if n.startswith("c32e390"): say("last scene in", c, n); return c
        a = look(who, ID)
        if a: strike(who, ID, 2500 if float(a["hp"]) > 4000 else 400)
        k += 1; time.sleep(1.0)
    say("no last scene", look("A", ID), look("B", ID))


def miss():
    c = last_scene("A")
    if not check("the last scene comes", c is not None): return
    f = "B" if c == "A" else "A"
    for x in "AB": lua(x, "B.god_off() coop8_revive_off=nil return 1")
    down, seen, t = False, None, time.time()
    while time.time() - t < 75 and not down:
        s = lua(c, STATE); n = lua(c, LAST)
        if (s, n) != seen: say(c, n, "| down", s); seen = (s, n)
        down = s.startswith("true") or "over true" in s
        time.sleep(1)
    if not check("the shot missed: that player goes down (no game over with a friend up)", lua(c, STATE).startswith("true"), lua(c, STATE)): return
    time.sleep(3); winshot.main(["", c, os.path.join("results", "bosses", "miranda_down.png"), "0.5"])
    x, y, z = lua(c, HERE_P).split(",")
    say("the friend goes to them:", lua(f, f"return tostring(B.warp({float(x) + .8:.2f},{y},{z}))"))
    up = False; t = time.time()
    while time.time() - t < 15 and not up:
        up = lua(c, STATE).startswith("false"); time.sleep(.5)
    check("the friend gets them up", up, lua(c, STATE))
    time.sleep(5)
    say(c, lua(c, LAST), "|", look("A", ID)); say(" " * 4, look("B", ID))
    a = lua(c, snip("_last_event.lua")); say(c, "still in an event:", a.replace("\n", " / ")[:300])
    # (bots 2026-12-23: got up, her end plays all the same, in both games)
    ends = lambda: ["c32e400" in lua(x, AT) or not lua(x, AT).startswith("400") for x in "AB"]
    t = time.time()
    while time.time() - t < 30 and not all(ends()): time.sleep(1)
    check("her end plays in both, or the fight goes on", all(ends()) or any((look(x, ID) or {}).get("jacked") == "false" for x in "AB"), [lua(x, AT) for x in "AB"])
    for x in "AB": lua(x, "return B.god_on()")


def hit():
    if "miss" in PARTS and any("c32e400" in lua(x, AT) for x in "AB"): return after()
    c = last_scene("B")
    if not check("the last scene comes" + (" again" if "miss" in PARTS else ""), c is not None): return
    seen, t = None, time.time()
    while time.time() - t < 150:
        n = lua(c, LAST)
        if n != seen: say(c, n); seen = n
        if n == "none": break
        if n not in ("c32e390_00", "c32e390_06"): time.sleep(2.5); say(lua(c, "GW_LAST='c32e390_06' " + WIN))
        time.sleep(.5)
    after()


def after():
    t, seen = time.time(), None
    while time.time() - t < 60:
        s = [lua(x, AT) for x in "AB"]
        if s != seen: say("A", s[0], "| B", s[1]); seen = s
        if all(not v.startswith("400") for v in s): break
        time.sleep(1)
    check("the story goes on in both", all(not v.startswith("400") for v in s), s)


if __name__ == "__main__":
    before = saves()
    if meet("Chapter3_2") and stage("miranda"):
        for x in "AB": lua(x, "return B.god_on()")
        if "miss" in PARTS: miss()
        if "hit" in PARTS: hit()
    else: check("reached the fight", False)
    check("both games run", alive_now()); check("saves unchanged", saves() == before)
    sys.exit(done("MIRANDA_END"))
