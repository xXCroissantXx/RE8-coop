"""t_goto_far.py (two bots, fresh.sh first; needs the owner's castle save in slot 4): "Go to my friend" while they are in a part of the castle that isn't
loaded here: the rooms there have to come, and our player stands on their floor. RESUME=1: both are in the castle already."""
import os, sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
from t_boss import *  # noqa: F401,F403
from hwlib import snip
FAR, ROOM = (-60.9, -18.0, -104.4), "st11_068_PrisonC_In1B"
env = lambda c: lua(c, snip("env_state.lua"))
def y(c): return float(env(c).rsplit(",", 2)[1])
def drawn(c):       # does this game have the room's folders on
    return lua(c, "local sc = sdk.call_native_func(sdk.get_native_singleton('via.SceneManager'), sdk.find_type_definition('via.SceneManager'), 'get_CurrentScene') "
                  f"local f = sc:call('findFolder(System.String)', '{ROOM}') return tostring(f ~= nil and f:call('get_Active'))")
def areas_log(c):
    import v8bots
    return "".join(l for l in open(os.path.join(v8bots.COPIES[c], "re2_framework_log.txt"), encoding="utf-8", errors="replace") if "[coop8_areas]" in l)
if __name__ == "__main__":
    before = saves()
    if not check("both games in the castle", bool(os.environ.get("RESUME")) or meet("slot4")): raise SystemExit(1)
    print("start\n  A", env("A"), drawn("A"), "\n  B", env("B"), drawn("B"))
    # A's way there on foot takes minutes: its game is told the room as the game's own item close-up tells it
    lua("A", f"sdk.get_managed_singleton('app.EnvSceneManager'):call('requestOverrideCurrentRoom(System.String)', '{ROOM}') return 1"); time.sleep(8)
    print("  A told the room:", env("A"), drawn("A"))
    lua("A", f"return B.warp({FAR[0]}, {FAR[1]}, {FAR[2]})"); time.sleep(3)
    lua("A", "sdk.get_managed_singleton('app.EnvSceneManager'):call('endOverrideCurrentRoom') return 1"); time.sleep(4)
    print("  A there:", env("A"), drawn("A"))
    check("A stands in the far room", drawn("A") == "true" and abs(y("A") - FAR[1]) < 1.5, env("A"))
    print("  B goes to A:", lua("B", "return tostring(coop8_go_to_friend(os.clock()))"))
    for k in range(6):
        time.sleep(2); print(f"  {2 * k + 2:2d} s B {env('B')} room here={drawn('B')}", flush=True)
    winshot.main(["", "B", "results/goto_far_B.png", "0.5"])
    check("the room is here for B too", drawn("B") == "true", env("B"))
    check("B's game knows where B is", ROOM.split("_")[1] in env("B").split()[0] or "Prison" in env("B").split()[0], env("B"))
    check("B stands beside A", abs(y("B") - y("A")) < 1.5, (env("A"), env("B")))
    check("A's room stayed A's", "PrisonC" in env("A").split()[0] and drawn("A") == "true" and "beside the friend" not in areas_log("A"), env("A"))
    check("no override left on", all("override= " in env(c) for c in "AB"), (env("A"), env("B")))
    check("both games run", alive_now()); check("saves unchanged", saves() == before)
    sys.exit(done("GOTOFAR"))
