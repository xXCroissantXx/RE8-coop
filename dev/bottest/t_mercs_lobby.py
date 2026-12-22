"""t_mercs_lobby.py (dev test, 2026-12-22): The Mercenaries from its own lobby. Both copies at the main menu, nothing known yet.
1. unknown: the mode's own menu is opened once by each game, which remembers what is unlocked; both back at the main menu.
2. known: the host picks the stage, the guest Chris; "Start the stage": both go in without a screen of the mode, the guest as Chris,
   the host as Ethan. 3. back at the main menu both are in the lobby, still this mode. python -I t_mercs_lobby.py [parts: learn start]"""
import json, os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mercslib import *  # noqa: E402,F401,F403
PARTS = sys.argv[1:] or ["learn", "start"]
FILE = {c: os.path.join(sp.COPIES[c]["dir"], "reframework", "data", "coop8_mercs.json") for c in "AB"} if "sp" in globals() else \
    {"A": r"C:\RE8-coop-test2\reframework\data\coop8_mercs.json", "B": r"C:\RE8-coop-test\reframework\data\coop8_mercs.json"}
WHO = "local p = sdk.get_managed_singleton('app.PropsManager'):get_field('<Player>k__BackingField') return tostring(p and p:call('get_Name'))"
ATMENU = "local s = sdk.call_native_func(sdk.get_native_singleton('via.SceneManager'), sdk.find_type_definition('via.SceneManager'), 'get_CurrentScene') local g = s:call('findGameObject(System.String)', 'GUIMainMenu') return tostring(not coop8_mercs_here() and g ~= nil and g:call('get_DrawSelf') == true and coop8_lobby_loading() ~= true)"
for c in "AB":
    lua(c, "coop8_session_fake = nil return 1"); lua(c, ms.PRE); lua(c, snip("keep_unpaused.lua")); lua(c, open("bot_prelude.lua", encoding="utf-8").read())
if "learn" in PARTS:
    for c in "AB":
        lua(c, "coop8_mercs.known, coop8_mercs.char = nil, nil return 1")
        if os.path.exists(FILE[c]): os.remove(FILE[c])
    check("nothing known", lua("A", "return tostring(coop8_mercs_known())") == lua("B", "return tostring(coop8_mercs_known())") == "nil")
    for c in "AB": lua(c, "return tostring(coop8_mercs_open_menu())")
    known = lambda: all(lua(c, "return tostring(coop8_mercs_known() ~= nil)") == "true" for c in "AB")
    check("the mode's menu tells what is unlocked", answer_boxes("AB", known, 60))
    k = {c: json.load(open(FILE[c])) for c in "AB" if os.path.exists(FILE[c])}
    check("remembered: The Village, Ethan and Chris", all(k.get(c, {}).get("chars") == "1100" and k[c]["stages"] == "100000000000" for c in "AB"), k)
    for c in "AB": lua(c, "return tostring(pcall(function() coop8_mercs_mgr('GameFlowManager'):call('ReturnMainMenu') end))")
if "start" in PARTS:
    r = [till(c, ATMENU, lambda x: x == "true", 40) for c in "AB"]
    check("both at the main menu", r == ["true", "true"], r)
    time.sleep(3); fakes(); lua("A", "coop8_session_fake.game = 'merc 0' return 1"); time.sleep(2.5)
    check("the host picks the mode", lua("B", "return tostring(coop8_lobby_set_game('merc', 0)) .. coop8_lobby_info().title") == "trueThe Mercenaries")
    check("the guest picks Chris", lua("A", "return tostring(coop8_mercs_set_char('chris')) .. coop8_lobby_look()") == "truechris_gear")
    lua("B", "coop8_mercs_set_char('ethan') return 1"); lua("A", "coop8_lobby_set_ready(true) return 1")
    t0 = time.time(); loads_on("A"); loads_on("B")
    lua("B", "for _, l in ipairs(coop8_lobby_session_lines('main')) do if l.label == 'Start the stage' then l.run() end end return 1")
    seen = set()
    def there():
        g = lua("A", "return tostring(coop8_mercs.go and coop8_mercs.go.phase)"); seen.add(g)
        return all(s.flow == 17 and s.play for s in (S("B"), S("A")))
    ok = answer_boxes("AB", there, 80); b, a = S("B"), S("A")
    check(f"both in the shop, no key pressed ({time.time() - t0:.0f} s)", ok, (b, a))
    check("the guest saw no character screen", "pick" not in seen and "make" not in seen, seen)
    check("one run", a.run == b.run not in ("nil", "own"), (b, a))
    who = (lua("B", WHO), lua("A", WHO)); check("the host is Ethan, the guest Chris", who == ("pl1000", "pl2001"), who)
    look = lambda c: lua(c, "return tostring(coop8_ghost_state and coop8_ghost_state().look or coop8_ghost_friend_look and coop8_ghost_friend_look())")
    print("   friend's look:", look("B"), look("A"))
if "start" in PARTS:
    st = till("B", "local L = coop8_lobby_data return tostring(L.started) .. coop8_lobby_game_text(coop8_lobby_game())", lambda x: x == "nilmerc 0", 6)
    check("the lobby is what was really started", st == "nilmerc 0", st)
    # a friend's Heisenberg has his own height in the mode (nobody here has him unlocked: A only says it is him)
    lua("A", "KEEP_OUT = KEEP_OUT or coop8_look_out coop8_look_out = function() return 'heisenberg' end return 1")
    size = "local r = coop8_ghost_body() return r and coop8_ghost_look_state().built_as == 'heisenberg' and string.format('%.4f', r:call('get_Transform'):call('get_LocalScale').y) or 'no'"
    r = till("B", size, lambda x: x == "1.0000", 25)
    check("a friend's Heisenberg at his own height", r == "1.0000", r)
    lua("A", "coop8_look_out, KEEP_OUT = KEEP_OUT, nil return 1")
end("TML")
