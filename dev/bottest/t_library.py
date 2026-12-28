"""t_library.py (two bots, fresh.sh first; the owner's castle save in slot 4): the library's daughter, her room loaded first (see t_armoury.py). Says who comes out,
the cold zones there, whether she can be hurt, and plays the fight out. RESUME=1: both are in the castle already."""
import os, sys, time
from os.path import abspath, dirname, join
sys.path.insert(0, dirname(abspath(__file__)))
import t_boss_tour as tour
import t_phases, winshot
from t_boss import *  # noqa: F401,F403
from hwlib import snip
FLOW, ROOM, AT, COLD = "c02_2_Sub_LibraryBattle", "st11_052_Library_In3F", (-30.55, -3.4, -45.77), snip("_cold.lua")
def y(c): return float(lua(c, snip("env_state.lua")).rsplit(",", 2)[1])
if __name__ == "__main__":
    before = saves()
    if not check("both games in the castle", bool(os.environ.get("RESUME")) or meet("slot4")): raise SystemExit(1)
    for c in "AB":
        lua(c, open(join(HERE, "story_lib.lua"), encoding="utf-8").read())
        lua(c, f"sdk.get_managed_singleton('app.EnvSceneManager'):call('requestOverrideCurrentRoom(System.String)', '{ROOM}') return 1")
    time.sleep(10); go(AT); time.sleep(3)
    for c in "AB": lua(c, "sdk.get_managed_singleton('app.EnvSceneManager'):call('endOverrideCurrentRoom') return 1")
    time.sleep(5); ys = [y(c) for c in "AB"]
    if not check("both stand in the library", all(abs(v - AT[1]) < 1.5 for v in ys), ys): raise SystemExit(1)
    st = lambda: lua("A", f"return tostring(coop8_story_flows()['{FLOW}'])")
    print("her fight's story line at", st())
    if st() == "0": print("started by hand:", lua("A", f'return SR.send_next("{FLOW}")')[-40:])
    ids = []
    for _ in range(45):
        time.sleep(1); ids = [i for i in tour.awake_bosses("A") if "em126" in i and i in tour.awake_bosses("B")]
        if ids: break
    for c in "AB": print(c, lua(c, COLD)); winshot.main(["", c, f"results/pre/library_{c}.png", "0.5"])
    if not check("a daughter is out in both", bool(ids), (st(), tour.awake_bosses("A"), tour.awake_bosses("B"))): sys.exit(done("LIBRARY"))
    t_phases.play_out(ids[0].split("/")[-1], ids[0], FLOW)
    for c in "AB": print(c, lua(c, COLD))
    check("saves unchanged", saves() == before); sys.exit(done("LIBRARY"))
