"""t_hostworld_menu.py (dev test, B in play, linked): joining from the main menu (the session faked, no Steam call).
    python -I t_hostworld_menu.py [fps|tps]
1. the host plays: the guest (A) gets the host's world first, then its Continue loads it: at the host's place, same view;
2. F9's Joining on "My own save": its own latest save, nothing asked of the host;
3. the host can't give it (in a scene) or doesn't answer: told why, its own save; the next join asks anew."""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hwlib import *  # noqa: F401,F403
from t_hostworld_menu_lib import TPS, FAKE, to_menu, join

before = saves()
lua("B", "BOT_WALK.follow2 = false coop8_join_state.role = 'host' return 1")
check("A at the main menu", to_menu("A"))
for name, setting, scene in (("host in a scene", "host", "scene"), ("no answer", "host", "silent"), ("host's world", "host", None), ("own save", "own", None)):
    if scene == "silent":
        lua("B", "HW_EVENT = coop8_hostworld_on_event coop8_hostworld_on_event = function() end return 1")
    if scene == "scene":
        lua("B", "HW_REFUSE = coop8_hostworld_refuse coop8_hostworld_refuse = function() return 'scene' end return 1")
    lua("B", "coop8_join_force('host') coop8_join_state.role = 'host' return 1")      # (a real session decides it)
    s0, t = info("A")["swaps"], time.time()
    join(setting)
    want = setting == "host" and not scene
    ok = into_play("A", swaps=s0 + 1 if want else None)
    a, b = info("A"), info("B")
    print(f"{name}: {time.time() - t:.0f} s", a)
    check(name + ": in play", ok)
    check(name + ": " + ("in the host's world" if want else "in its own"), a.get("borrowed") == want and a["swaps"] == s0 + want)
    check(name + ": the view", a.get("tps") == TPS, a.get("tps"))
    if want:
        d = ((a["x"] - b["x"]) ** 2 + (a["z"] - b["z"]) ** 2) ** .5
        check(name + ": at the host's place", d < 6, f"{d:.1f} m")
        check(name + ": joined", until("A", "return tostring(coop8_join_role())", 90, "guest"))
    if scene:
        print(name + ":", lua("A", "return (coop8_join_state.msg_force or coop8_join_state.msg)"))
        lua("B", "coop8_hostworld_refuse, coop8_hostworld_on_event = HW_REFUSE or coop8_hostworld_refuse, HW_EVENT or coop8_hostworld_on_event HW_REFUSE, HW_EVENT = nil, nil return 1")
    lua("A", "BOT_WALK.follow2 = false return 1")
    to_menu("A")
lua("A", "coop8_session_fake = nil coop8_join_world = 'host' return 1")
lua("B", "coop8_join_force(nil) return 1")
check("saves unchanged", saves() == before)
sys.exit(done("THWM"))
