"""t_title_wait.py (dev test, one bot, NOTHING IS WRITTEN: Continue only reads the latest save): a guest's start must wait for the
title screen to be gone. A game started while it is still closing (~0.6 s after it is pressed) leaves it behind, half destroyed:
the next trip to the main menu takes it again, it finishes, and the game stays black (bots 2026-12-17: 10 of 50 trips by script).
Here a join comes the moment the title is pressed (a fake session; our own save is loaded, not the host's world), and the game's
load is watched: how many title screens are there when it is asked for? Then: does the next trip to the main menu show the title?
    python -I t_title_wait.py B [rounds]"""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hwlib import *  # noqa: F401,F403
from t_hostworld_menu_lib import FAKE

c = sys.argv[1]
rounds = int(sys.argv[2]) if len(sys.argv) > 2 else 3
MENU = "local s = sdk.get_managed_singleton('app.SceneTransitionManager') return tostring(pcall(s.call, s, 'requestMainMenuJump', false))"
WATCH = """TW = { titles = nil, t = nil }
if not TW_HOOK then TW_HOOK = true
    for _, n in ipairs({ 'requestLoadGameJump', 'requestNewGameJump' }) do
        for _, m in ipairs(sdk.find_type_definition('app.SceneTransitionManager'):get_methods()) do
            if m:get_name() == n then sdk.hook(m, function()
                if TW and TW.titles == nil then TW.titles, TW.t = #B.find_all('app.GUITitle'), os.clock() - (TW.press or 0) end
            end, function(r) return r end) end
        end
    end
end
TW_WORLD = coop8_join_world
return 1"""
JOIN = ("coop8_join_world = 'own' " + (FAKE % "none")[:-len(" return 1")] + " coop8_lobby_note_join('109775241000000001', 'Chapter 2-1') "
        "TW.press = os.clock() B.find_all('app.GUITitle')[1]:call('onMainMenu') " + (FAKE % "joined"))
def TW_EARLY(c):
    """the load came while the main menu was new (the title still going away)"""
    return lua(c, "return tostring(TW.t ~= nil and TW.t < 1.2)") == "true"


UNDO = "coop8_session_fake = nil coop8_join_world = TW_WORLD return 1"
lua(c, snip("title_trace.lua"))
lua(c, "BOT_WALK = BOT_WALK or {} BOT_WALK.on, BOT_WALK.follow2, BOT_FOLLOW = false, false, false return 1")
lua(c, WATCH)
early, lost, n = 0, 0, 0
try:
    for r in range(rounds):
        lua(c, MENU)
        if not sp.wait_gui(c, "GUITitle", 60):
            print("   (no title before the round: asked again)", flush=True); lua(c, MENU); sp.wait_gui(c, "GUITitle", 60)
        time.sleep(2.5)
        lua(c, "TW.titles, TW.t, TW.press = nil, nil, nil return 1")
        lua(c, JOIN)
        asked = until(c, "return tostring(TW.titles ~= nil)", 30)
        at = lua(c, "return tostring(TW.titles) .. ' title screen(s), ' .. string.format('%.2f', TW.t or -1) .. ' s after the press'")
        ok = into_play(c, 120)
        lua(c, UNDO)
        time.sleep(4)
        lua(c, "TT.log = {} return 1")
        lua(c, MENU)
        came = sp.wait_gui(c, "GUITitle", 30) or sp.wait_gui(c, "GUIMainMenu", 3)
        n += 1
        early += not asked or not ok or TW_EARLY(c)
        lost += not came
        print(f"round {r + 1}: the load asked for with {at}; in play {ok}; the next title: {came}", flush=True)
        if not came:
            print("   LOST:", lua(c, "return table.concat(TT.log, ' / ')")[-900:], flush=True)
            lua(c, MENU); sp.wait_gui(c, "GUITitle", 60)
finally:
    lua(c, UNDO)
check(f"the guest's start comes, once the title is gone ({early} of {n} too early or never)", n > 0 and early == 0)
check(f"the next trip shows the title ({lost} of {n} lost)", lost == 0)
sys.exit(done("TTWAIT"))
