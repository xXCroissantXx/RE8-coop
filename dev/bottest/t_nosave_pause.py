"""t_nosave_pause.py (dev test, two bots in play, linked; NOTHING IS WRITTEN): the pause menu's Restart for a guest (A) with no save.
    python -I t_nosave_pause.py            (Esc to A's window, once the owner is idle: the menu exists only while open)"""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hwlib import *  # noqa: F401,F403

MENU = """local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local go = sc:call("findGameObject(System.String)", "GUIPause") local pm = go and go:call("getComponent(System.Type)", sdk.typeof("app.GUIPauseMenu")) """
OPEN = MENU + "return tostring(go ~= nil and go:call('get_DrawSelf') == true)"
before = saves()
try:
    lua("B", "if BOT_WALK then BOT_WALK.follow2 = false end coop8_join_force('host') coop8_join_state.role = 'host' return 1")
    lua("A", snip("ns_hide.lua"))
    lua("A", "if BOT_WALK then BOT_WALK.follow2 = false end NS_HIDE, coop8_menu_save_seen = true, false coop8_join_force('joiner') return 1")
    check("A has no saves", lua("A", "return tostring(coop8_coopsave_none())") == "true")
    s = info("A")["swaps"]
    lua("A", "return tostring(coop8_hostworld_load_now('Bot B'))")
    check("A in the host's world", into_play("A", 150, swaps=s + 1))
    lua("A", "if BOT_WALK then BOT_WALK.follow2 = false end return 1")
    time.sleep(6)
    s = info("A")["swaps"]
    import botkeys
    lua("A", "if bot.unpause then bot.unpause.on = false end return 1")
    for n in (1, 2):
        print("before Esc", n, ": open", lua("A", OPEN), "closed by the harness so far", lua("A", "return tostring(bot.unpause and bot.unpause.closed)"), flush=True)
        botkeys.send("A", "seq", ["esc", "wait:1"])
        if until("A", OPEN, 5):
            break
    check("the pause menu is open", lua("A", OPEN) == "true")
    r = lua("A", MENU + "if not pm then return 'no menu object' end pm:call('onRestartDecide') return 'asked'")
    check("its Restart", r == "asked", r)
    ok = into_play("A", 150, swaps=s + 1)
    time.sleep(5)
    a, b = info("A"), info("B")
    check("  in the host's world again", ok and a["borrowed"], a.get("msg"))
    check("  still without a save", lua("A", "return tostring(coop8_hostworld.nosave)") == "true")
    check("  at the host's place", ok and ((a["x"] - b["x"]) ** 2 + (a["z"] - b["z"]) ** 2) ** .5 < 6)
    check("  the game isn't left stopped", lua("A", OPEN) != "true" and lua("A", "return tostring(coop8_in_play())") == "true")
finally:
    lua("A", "if bot.unpause then bot.unpause.on = true end NS_HIDE = false coop8_join_force(nil) return 1")
    lua("B", "coop8_join_force(nil) return 1")
check("saves unchanged", saves() == before)
sys.exit(done("TNP"))
