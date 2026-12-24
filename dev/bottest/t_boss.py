"""t_boss.py (dev test, two bots, linked): a boss shared by two games. The host (B) starts the boss's chapter, the guest (A) loads
the host's world, the boss is brought out at its spawn point with both players by it. Each hits it (its health must agree), it is
followed for 15 s (its place must agree), and A, then B if it still stands, kills it.
    python -I t_boss.py dimitrescu|lady|daughter|heisenberg|armour|miranda|... (BOSSES below)
Not the fight as the story stages it: no arena steps, no vehicles, no cutscenes."""
import os, re, sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
from ch_start import *  # noqa: F401,F403
import load_slot, winshot

BOSSES = {  # chapter, spawn id, (a spot to stand, else its spawn point)
    "dimitrescu": ("slot4", "c02_2_EnemySet_MutationMadamBoss/em1230_SpawnInfo", None),
    "lady": ("slot4", "c02_2_EnemySet_Madam/em1000_SpawnInfo_01", None),
    "daughter": ("slot4", "c02_2_EnemySet_Witch/em1261_Spawn_Witch_00", None),
    "angie": ("Chapter2_3", "c02_3_EnemySet_Angie/em1370_SpawnInfo_00", None),
    "heisenberg": ("Chapter2_7", "c02_7_EnemySet_boss/em1310_SpawnInfo", None),
    "armour": ("Chapter3_1", "c03_1_ArmorBass/em1061_SpawnInfo_04A_00", None),
    "miranda": ("Chapter3_2", "c03_2_EnemySet_Miranda/em1320_SpawnInfo", None),
}
NODE = {"heisenberg": 200, "armour": 800, "miranda": 300}        # the main story's step the fight is in (as far as known)
START_AT = {"armour": "10.9,-66.5,80.5"}
STAGE_S = int(os.environ.get("STAGE_S", "240"))
QUIET = "BOT_WALK = BOT_WALK or {} BOT_WALK.follow2, BOT_WALK.on = false, false if BOT_FIGHT then BOT_FIGHT.on = false end return B.god_on()"


def meet(ch):
    """both games in the host's world"""
    if ch == "slot4":
        load_slot.main("B", "4")
    elif not start("B", ch):
        return False
    past_scenes("B", 90)
    load_slot.main("A", "3", "fps")
    for c in "AB":
        lua(c, open(join(HERE, "bot_prelude.lua"), encoding="utf-8").read()); lua(c, QUIET)
    time.sleep(8)
    lua("B", "coop8_join_state.role = 'host' return 1"); lua("A", "coop8_join_state.role, coop8_join_state.phase = 'guest', nil return 1")
    n = info("A")["swaps"]
    if lua("A", "return tostring(coop8_hostworld_load_now('Bot B'))") != "true":
        print("the guest can't ask:", info("A")); return False
    if not into_play("A", swaps=n + 1):
        return False
    lua("A", QUIET)
    return until("A", "return tostring(coop8_join_role())", 90, "guest")


SEE = """local e = coop8_enemies.tracked['%s'] local l = (coop8_enemies.live or {})['%s']
local function s(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
if not e then return json.dump_string({ out = false, spawned = l and s(l.info.call, l.info, 'get_isSpawned'), done = l and s(l.info.call, l.info, 'get_isCompleted'), known = l ~= nil }) end
local p = e.go:call('get_Transform'):call('get_Position') local me = B.player():call('get_Transform'):call('get_Position')
local mo = s(e.go.call, e.go, 'getComponent(System.Type)', sdk.typeof('via.motion.Motion')) local l0 = mo and s(mo.call, mo, 'getLayer', 0)
return json.dump_string({ out = true, hp = s(e.dc.call, e.dc, 'get_health'), max = s(e.dc.call, e.dc, 'get_maxHealth'), dead = s(e.dc.call, e.dc, 'get_isDead'), x = p.x, y = p.y, z = p.z,
  copy = coop8_enemies.puppets['%s'] ~= nil, clip = l0 and s(l0.call, l0, 'get_MotionID'), bank = l0 and s(l0.call, l0, 'get_MotionBankID'), drawn = s(e.go.call, e.go, 'get_DrawSelf'), event = coop8_event_running(os.clock()) == true,
  me = { me.x, me.y, me.z } })"""


def see(c, i):
    try:
        return json.loads(lua(c, SEE % (i, i, i)))
    except ValueError:
        return {"error": True}


def both(i):
    return see("A", i), see("B", i)


def short(s):
    return {k: (round(v, 1) if isinstance(v, float) else v) for k, v in s.items() if k != "me"}


def hit(c, i, n, h0):
    """our player's hit for n; a boss no plain hit hurts (Heisenberg: only his weak points, with the tank's cannon): its health lowered
    in this game as such a hit would"""
    lua(c, f"return B.hurt('{i}', {max(50, n):.0f})"); time.sleep(3)
    if (see(c, i).get("hp") or 0) > h0 - 1:
        lua(c, f"coop8_enemies_our_attack(os.clock()) local d = coop8_enemies.tracked['{i}'].dc d:call('setHealth(System.Single, System.Single)', {h0 - n:.1f}, d:call('get_maxHealth')) return 1")
        print(f"    (a plain hit does nothing to it: {c}'s health of it set to {h0 - n:.0f})"); time.sleep(3)


def alive(tag):
    gone = {"A", "B"} - set(sp.copy_pids())
    return check(tag + ": both games run", not gone, gone or "")


def alive_now():
    return {"A", "B"} <= set(sp.copy_pids())


def go(spot):
    for c, dx in (("A", 3.0), ("B", -3.0)):
        lua(c, f"return B.warp({spot[0] + dx}, {spot[1] + 0.3}, {spot[2]})")


def stage(name):
    """the story stepped to the fight, the boss awake in both games and both players by it -> its story flow, or None"""
    ch, i, spot = BOSSES[name]
    flow = {"slot4": "c02_2_Main", "Chapter2_3": "c02_3_Main", "Chapter2_7": "c02_7_Main", "Chapter3_1": "c03_1_Main", "Chapter3_2": "c03_2_Main"}[ch]
    for c in "AB":
        lua(c, open(join(HERE, "story_lib.lua"), encoding="utf-8").read())
    t, last, steps, hold = time.time(), None, 0, time.time()
    awake = lambda s: s.get("out") and s.get("drawn") and s.get("y", -100) > -90 and not s.get("dead")
    while time.time() - t < STAGE_S:
        if not alive_now():
            break
        a, b = both(i)
        node = lua("B", f"return tostring(coop8_story_flows()['{flow}'])")
        if node != last:
            print(f"  {time.time() - t:4.0f} s  B on {flow} {node}, A on", lua("A", f"return tostring(coop8_story_flows()['{flow}'])"), flush=True); last, hold = node, time.time()
        if awake(b) and not b["event"] and (not node.isdigit() or int(node) >= NODE.get(name, 0)):
            break
        busy = [c for c in "AB" if lua(c, "return tostring(coop8_event_running(os.clock()) == true or coop8_in_play() ~= true)") == "true"]
        if busy:
            if lua("B", "return tostring(coop8_skip_scene('bot'))") != "true" and time.time() - hold > 60 and "B" in busy:
                lua("B", f'return SR.send_next("{flow}")'); hold = time.time()     # (a state you play in: nothing to skip)
        elif time.time() - hold > 5 and (steps == 0 or not b.get("out") or time.time() - hold > 25):
            lua("B", f'return SR.send_next("{flow}")'); steps += 1; hold = time.time()
        time.sleep(2)
    for _ in range(20):
        a, b = both(i)
        if awake(a) and awake(b):
            break
        time.sleep(1)
    print(f"  after {steps} story steps, {time.time() - t:.0f} s:\n  A", short(a), "\n  B", short(b), flush=True)
    if not alive(name) or not check(name + ": awake in both games", awake(a) and awake(b)):
        return
    d = min(((s["me"][0] - b["x"]) ** 2 + (s["me"][1] - b["y"]) ** 2 + (s["me"][2] - b["z"]) ** 2) ** .5 for s in (a, b))
    if d > 12:                          # (it waits for a player to come near)
        for k in range(2):
            go((b["x"], b["y"], b["z"])); time.sleep(3)
        print(f"  the players were {d:.0f} m off: both put 3 m from it")
        time.sleep(10)
    if name in START_AT:                # (his fight starts as a player walks into the hall, in each game for its own; A first, B 15 s behind)
        for c in "AB":
            lua(c, "return tostring(B.warp(%s))" % START_AT[name]); time.sleep(15)
    time.sleep(3)
    return flow


def fight(name):
    i, flow = BOSSES[name][1], stage(name)
    if not flow:
        return
    far, clips, runs, n = [], 0, set(), 0
    for _ in range(30):
        a, b = both(i)
        if not (a.get("out") and b.get("out")):
            break
        n += 1
        far.append(((a["x"] - b["x"]) ** 2 + (a["y"] - b["y"]) ** 2 + (a["z"] - b["z"]) ** 2) ** .5)
        clips += a.get("clip") == b.get("clip"); runs.add(("A" if not a["copy"] else "") + ("B" if not b["copy"] else ""))
        time.sleep(0.5)
    far.sort()
    print("  A", short(a), "\n  B", short(b))
    winshot.main(["", "A", f"results/boss_{name}_A.png"]); winshot.main(["", "B", f"results/boss_{name}_B.png"])
    check(name + ": run by one game", runs <= {"A", "B"}, runs)
    check(name + ": same place", far and far[len(far) // 2] < 1.0, f"median {far[len(far) // 2]:.2f} m, worst {far[-1]:.2f} m, same clip {clips}/{n}" if far else "gone")
    for c, o in (("A", "B"), ("B", "A")):
        h0 = see(c, i).get("hp") or 0
        hit(c, i, h0 * 0.1, h0)
        a, b = both(i)
        check(f"{name}: {c}'s hit counts in both", a.get("hp") and b.get("hp") and a["hp"] < h0 - 1 and abs(a["hp"] - b["hp"]) < 2, f"{h0:.0f} -> A {a.get('hp')}, B {b.get('hp')} of {a.get('max')}")
    fl0 = lua("B", f"return tostring(coop8_story_flows()['{flow}'])")
    # down to a third in steps (phases), then the kill
    for share in (0.6, 0.35):
        s = see("A", i)
        if s.get("hp") and s["hp"] > s["max"] * share:
            hit("A", i, s["hp"] - s["max"] * share, s["hp"])
            a, b = both(i); print(f"  at {share:.0%}: A", short(a), "\n          B", short(b))
    if not alive(name):
        return
    a, b = both(i)
    if a.get("out") and b.get("out"):
        check(name + ": health agrees after the phases", abs((a.get("hp") or 0) - (b.get("hp") or 0)) < 2, (a.get("hp"), b.get("hp")))
    for c in "AB":
        lua(c, f"return B.hurt('{i}', 1000000)"); time.sleep(6)
        a, b = both(i)
        gone = [bool(s.get("dead") or s.get("done") or not s.get("out")) for s in (a, b)]
        print(f"  {c} killed it: A", short(a), "\n                B", short(b))
        if any(gone):
            break
    if not any(gone):                   # (no plain hit ends it: dead in the game that runs it, as its last real hit would)
        r = "A" if see("B", i).get("copy") else "B"
        lua(r, f"coop8_enemies_our_attack(os.clock()) local d = coop8_enemies.tracked['{i}'].dc d:call('setHealth(System.Single, System.Single)', 0.0, d:call('get_maxHealth')) return 1")
        time.sleep(3)
        a, b = both(i)
        check(name + f": dead in {r}'s game, so in the other's too", all(s.get("dead") or not s.get("out") for s in (a, b)), (a.get("hp"), a.get("dead"), b.get("hp"), b.get("dead")))
    end = time.time() + 40
    while time.time() < end:            # (most bosses end in a scene: the story goes on from the fight's step, the enemy never "dead")
        a, b = both(i)
        gone = [bool(s.get("dead") or s.get("done") or not s.get("out")) for s in (a, b)]
        fl = [lua(c, f"return tostring(coop8_story_flows()['{flow}'])") for c in "AB"]
        if all(gone) or (fl[0] == fl[1] != fl0):
            break
        if lua("B", "return tostring(coop8_event_running(os.clock()))") == "true":
            lua("B", "return tostring(coop8_skip_scene('bot'))")
        time.sleep(2)
    check(name + ": beaten in both", all(gone) or (fl[0] == fl[1] != fl0), f"dead {gone}; story {fl0} -> A {fl[0]}, B {fl[1]}")
    time.sleep(8); alive(name)
    print("  story: A", state("A").get("flows"), "\n         B", state("B").get("flows"))


if __name__ == "__main__":
    before, at = saves(), None
    for name in sys.argv[1:]:
        print("==", name, flush=True)
        if BOSSES[name][0] != at:
            at = BOSSES[name][0]
            if not check(name + ": both games in " + at, meet(at), ""):
                at = None; continue
        fight(name)
    check("saves unchanged", saves() == before)
    sys.exit(done("TBOSS"))
