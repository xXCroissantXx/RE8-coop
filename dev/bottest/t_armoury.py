"""t_armoury.py (two bots, fresh.sh first; the owner's castle save in slot 4): the armoury's daughter (em1261_Spawn_Witch_04) beaten by both players, with her room
loaded first (without it both fall through the map and she flies after them for good: castle_fights.py, 2026-12-27). RESUME=1: both are in the castle already."""
import os, sys, time
from os.path import abspath, dirname, join
sys.path.insert(0, dirname(abspath(__file__)))
import t_boss_tour as tour
import t_phases, winshot
from t_boss import *  # noqa: F401,F403
from hwlib import snip
I, FLOW, ROOM, AT = "c02_2_EnemySet_Witch/em1261_Spawn_Witch_04", "c02_2_Sub_ArsenalBattle", "st11_036_DisplayRoom_In3F", (-80.6, 0.2, 0.1)
def y(c): return float(lua(c, snip("env_state.lua")).rsplit(",", 2)[1])
COLD = snip("_cold.lua")
def wall(c): return next((l.split("broken=")[1].split()[0] for l in lua(c, COLD).splitlines() if "sm83_227_Wall_00" in l), "none")
BLOW = """for _, c in ipairs(coop8_elements(sdk.call_native_func(sdk.get_native_singleton('via.SceneManager'), sdk.find_type_definition('via.SceneManager'), 'get_CurrentScene')
    :call('findComponents(System.Type)', sdk.typeof('app.WitchColdArea'))) or {}) do local pc = c:get_field('PropsConfigure')
    if pc and pc:call('get_GameObject'):call('get_Name'):find('sm83_227_Wall_00') then pc:call('get_order'):call('PropsBreakSet', true, true, false, false) return 'blown' end end return 'no wall'"""
if __name__ == "__main__":
    before = saves()
    if not check("both games in the castle", bool(os.environ.get("RESUME")) or meet("slot4")): raise SystemExit(1)
    for c in "AB":
        lua(c, open(join(HERE, "story_lib.lua"), encoding="utf-8").read())
        lua(c, f"sdk.get_managed_singleton('app.EnvSceneManager'):call('requestOverrideCurrentRoom(System.String)', '{ROOM}') return 1")
    time.sleep(10); go(AT); time.sleep(3)
    for c in "AB": lua(c, "sdk.get_managed_singleton('app.EnvSceneManager'):call('endOverrideCurrentRoom') return 1")
    time.sleep(5); ys = [y(c) for c in "AB"]
    if not check("both stand in the armoury", all(abs(v - AT[1]) < 1.5 for v in ys), ys): raise SystemExit(1)
    if I not in tour.awake_bosses("A"): print("her fight's story line:", lua("A", f'return SR.send_next("{FLOW}")')[-40:])
    for _ in range(30):
        time.sleep(1)
        if all(I in tour.awake_bosses(c) for c in "AB"): break
    check("she is out in both", all(I in tour.awake_bosses(c) for c in "AB"))
    time.sleep(4)
    for c in "AB": winshot.main(["", c, f"results/pre/armoury_{c}.png", "0.5"])
    # warm, she can't be hurt (the game's own rule); the wall is blown by the player whose game does NOT run her
    for k in range(4): t_phases.strike("AB"[k % 2], I, 300); time.sleep(1)
    a, b = t_phases.look("A", I), t_phases.look("B", I); hp = [float(x["hp"]) for x in (a, b)]
    check("warm, she takes nothing in both", hp == [float(a["max"])] * 2, hp)
    w = "A" if a["copy"] == "true" else "B"
    check("the wall stands in both", wall("A") == wall("B") == "false", (wall("A"), wall("B")))
    print("wall blown in", w, "(she is run by the other):", lua(w, BLOW)[-40:])
    time.sleep(4); check("the wall is down in both", wall("A") == wall("B") == "true", (wall("A"), wall("B")))
    for c, dx in (("A", 1.0), ("B", -1.0)): lua(c, f"return B.warp({-85.4 + dx}, 0.1, 0.6)")
    t_phases.play_out("Witch_04", I, FLOW)
    for c in "AB": winshot.main(["", c, f"results/pre/armoury_end_{c}.png", "0.5"])
    ys = [y(c) for c in "AB"]; check("both still stand in the castle", all(v > -30 for v in ys), ys)
    check("saves unchanged", saves() == before); sys.exit(done("ARMOURY"))
