"""t_title_lost.py (dev test, one bot, NOTHING IS WRITTEN): the black screen on the way to the main menu. The title screen is pressed
away, and a game is started a set time after the main menu is drawn (the mod's own guest start waits for nothing more); later the
player goes back to the main menu: does the title screen come?
    python -I t_title_lost.py A [rounds] [delay ...]        (delays in seconds after the main menu is drawn; default 0 0.1 0.3 1)
    python -I t_title_lost.py A [rounds] play [secs ...]    (started at once; seconds in play before the trip back to the menu)
    python -I t_title_lost.py A [rounds] save [secs ...]    (in play 6 s, then a checkpoint asked for (the save guard stops it), the
                                                             trip back to the menu that many seconds after)
The round's line says how far the title screen had gone when the game started, and the title trace when it was lost."""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hwlib import *  # noqa: F401,F403

c = sys.argv[1]
MODE = next((a for a in sys.argv[2:] if a in ("play", "save")), "start")
nums = [float(x) for x in sys.argv[2:] if x not in ("play", "save")]
rounds = int(nums[0]) if nums else 3
delays = nums[1:] or [0.0, 0.1, 0.3, 1.0]
MENU = "local s = sdk.get_managed_singleton('app.SceneTransitionManager') return tostring(pcall(s.call, s, 'requestMainMenuJump', false))"
# the press, then every frame: once the main menu is drawn, wait the delay and start (as the mod's join does: requestNewGameJump
# here, the load the guest's Continue would ask for comes the same way)
PRESS = """local function menu_drawn()
    local sc = sdk.call_native_func(sdk.get_native_singleton('via.SceneManager'), sdk.find_type_definition('via.SceneManager'), 'get_CurrentScene')
    local go = sc and sc:call('findGameObject(System.String)', 'GUIMainMenu')
    return go ~= nil and go:call('get_DrawSelf') == true
end
local function title()
    local t = B.find_all('app.GUITitle')[1]
    if not t then return 'gone' end
    local go = t:call('get_GameObject')
    return 'there drawn ' .. tostring(go:call('get_DrawSelf'))
end
TL = { t = os.clock(), wait = %s, menu = nil }
B.find_all('app.GUITitle')[1]:call('onMainMenu')
if not TL_HOOK then TL_HOOK = true re.on_application_entry('UpdateBehavior', function()
    local T = TL
    if not T or T.done then return end
    local ok, e = pcall(function()
        if not T.menu and T.menu_drawn() then T.menu = os.clock() T.at_menu = T.title() end
        if T.menu and os.clock() - T.menu >= T.wait then
            T.done, T.at_start = true, T.title()
            local s = sdk.get_managed_singleton('app.SceneTransitionManager')
            T.ok = pcall(s.call, s, 'requestNewGameJump', 'Chapter2_3', true)
        end
    end)
    if not ok then T.done, T.err = true, tostring(e) end
end) end
TL.menu_drawn, TL.title = menu_drawn, title
return 'pressed'"""
SAID = ("return string.format('main menu %.2f s after the press (title %s), started %.2f s after it (title %s) ok %s %s', "
        "(TL.menu or 0) - TL.t, tostring(TL.at_menu), os.clock() - (TL.menu or os.clock()), tostring(TL.at_start), tostring(TL.ok), tostring(TL.err or ''))")
lua(c, snip("title_trace.lua"))
lua(c, "BOT_WALK = BOT_WALK or {} BOT_WALK.on, BOT_WALK.follow2, BOT_FOLLOW = false, false, false return 1")
tally = {d: [0, 0] for d in delays}
for r in range(rounds):
    for d in delays:
        lua(c, MENU)
        if not sp.wait_gui(c, "GUITitle", 60):
            print("   (lost before the round: asked again)", flush=True); lua(c, MENU)
            if not sp.wait_gui(c, "GUITitle", 60):
                print("STOP: no title screen at all"); sys.exit(2)
        time.sleep(2.5)
        lua(c, PRESS % (d if MODE == "start" else 0.3))
        if not until(c, "return tostring(TL.done == true)", 20):
            print(f"{d:4.1f} s: never started", lua(c, SAID), flush=True); continue
        said = lua(c, SAID)
        ok = into_play(c, 120)
        if MODE == "play":
            time.sleep(d)
        elif MODE == "save":
            time.sleep(6)
            lua(c, "local m = sdk.get_managed_singleton('app.SaveLoadFlowManager') return tostring(pcall(m.call, m, 'requestAutoSave'))")
            time.sleep(d)
        else:
            time.sleep(4)
        lua(c, "TT.log = {} TT.note('-- to the main menu') return 1")
        lua(c, MENU)
        came = sp.wait_gui(c, "GUITitle", 30) or sp.wait_gui(c, "GUIMainMenu", 3)
        tally[d][0] += 1
        print(f"{d:4.1f} s: {said}; in play {ok}; next title: {came}", flush=True)
        if not came:
            tally[d][1] += 1
            print("   LOST:", lua(c, "return table.concat(TT.log, ' / ')")[-1500:], flush=True)
for d, (n, lost) in tally.items():
    print(f"{MODE} {d}: {lost} of {n} next trips lost the title")
print("TTITLE", sum(l for _, l in tally.values()), "lost of", sum(n for n, _ in tally.values()))
