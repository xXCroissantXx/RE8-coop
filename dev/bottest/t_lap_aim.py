"""t_lap_aim.py (dev test, bot A alone at the main menu; NOTHING IS WRITTEN: the save guard is on, marks in memory only):
a load the mod aims at another slot than the game's own pick ("Continue co-op game", a guest's start), when one of the two is
a finished game. The game's Continue asks canLapNewGame(its own pick) before the load and again after it: a finished game there
gave the New Game+ difficulty screen though the load went to another save (bot A, 2026-12-18). The mod has the game asked about
the slot that is really loaded (coop8_coopsave_lap_slot, coop8_hostworld.lua's hooks).
    python -I t_lap_aim.py [off]      (off: without the mod's rule, to see the game's own: fails; start the copies anew after it)
The screens: GUIDifficulty stays "drawn" for good once shown, so the main menu's own flag (isLapNewGame) is read instead."""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hwlib import *  # noqa: F401,F403
import winshot
from t_hostworld_menu_lib import to_menu

MARK = """local l = sdk.get_managed_singleton('app.GameRecordManager'):get_field('SystemSaveDataInstance'):get_field('SaveConvertUnits')
LA = LA or {}
for _, u in ipairs(coop8_elements(l)) do
    local n = u:get_field('SlotNo')
    if n == %d then if LA[n] == nil then LA[n] = u:get_field('JustAfter') end u:set_field('JustAfter', true) end
end
return tostring(sdk.get_managed_singleton('app.GameRecordManager'):call('canLapNewGame', %d))"""
UNMARK = """local l = sdk.get_managed_singleton('app.GameRecordManager'):get_field('SystemSaveDataInstance'):get_field('SaveConvertUnits')
local t = {}
for _, u in ipairs(coop8_elements(l)) do
    local n = u:get_field('SlotNo')
    if LA and LA[n] ~= nil then u:set_field('JustAfter', LA[n]) LA[n] = nil end
    if n >= 0 and u:get_field('JustAfter') == true then t[#t + 1] = n end
end
return 'marked: ' .. table.concat(t, ' ')"""
NEWEST = "local st, n = coop8_coopsave_stamps(), nil for s, t in pairs(st or {}) do if not n or t > st[n] then n = s end end return tostring(n)"
STATE = "local C = coop8_coopsave return 'next ' .. tostring(C.next and C.next.slot) .. ' asking ' .. tostring(C.asking and C.asking.slot)"


def state():
    return lua("A", snip("lap_state.lua"), 5)


def start(name, marked, aimed):
    """at the main menu, slot `marked` a finished game; then a Continue, aimed (ours) or the game's own -> what was asked"""
    check(name + ": at the main menu", to_menu("A"), state())
    lua("A", snip("lap_trace.lua"))
    check(name + f": slot {marked} is a finished game", lua("A", MARK % (marked, marked)) == "true")
    time.sleep(2)
    lua("A", "LAPT.log, LAPT.t0 = {}, os.clock() return 1")
    if aimed is None:
        lua("A", "return tostring(coop8_gamemenu_call('main', 'onContinueDecide'))")
    else:
        lua("A", f"coop8_coopsave_load_next({aimed}) return tostring(coop8_coopsave_continue())")       # (as "Continue co-op game" does)
    lua("A", snip("nk_confirm.lua"))                  # ("press F" after a load, as the player would)


def settle(secs=110):
    """-> the state once it is the difficulty screen (the menu's own flag) or in play"""
    end, s = time.time() + secs, ""
    while time.time() < end:
        time.sleep(1)
        s = state()
        if "menuLap=true" in s or ("play=true" in s and "moving=false" in s):
            time.sleep(3)
            return state()
        if "moving=true" in s and "SceneLoading" in s:
            lua("A", snip("nk_confirm.lua"))
    return s


def asked():
    return lua("A", "return table.concat(LAPT.log, ', ')")


before = saves()
lua("A", "BOT_WALK = BOT_WALK or {} BOT_WALK.follow2, BOT_WALK.on = false, false coop8_join_force(nil) return 1")
if "off" in sys.argv[1:]:
    lua("A", "LA_RULE = coop8_coopsave_lap_slot coop8_coopsave_lap_slot = function(s) return s end return 1")
try:
    newest = int(lua("A", NEWEST))
    other = 3 if newest != 3 else 4
    print("   the game's own pick (its newest save): slot", newest, "- the other save: slot", other)

    # 1: the game's own rule, nothing aimed: its pick is a finished game -> the New Game+ difficulty screen, no load
    start("the game's own Continue", newest, None)
    s = settle(20)
    print("  ", s, "| asked:", asked())
    check("the game's own Continue: the New Game+ difficulty screen", "menuLap=true" in s and "play=false" in s, s)

    # 2: a finished game aimed at, the game's pick isn't one -> the same screen; backed out of, the aim is off
    print("  ", lua("A", UNMARK))
    start("aimed at a finished game", other, other)
    s = settle(20)
    print("  ", s, "| asked:", asked())
    check("aimed at a finished game: the New Game+ difficulty screen", "menuLap=true" in s and "play=false" in s, s)
    check("aimed at a finished game: asked about that slot", f"canLapNewGame({other})=1" in asked(), asked())
    check("aimed at a finished game: the aim waits for the difficulty", lua("A", STATE) == f"next {other} asking {other}", lua("A", STATE))
    sp.gui_call("A", "app.GUIMainMenu", "onCancelDifficulty")
    time.sleep(1)
    check("the difficulty screen backed out of: the aim is off", lua("A", STATE) == "next nil asking nil", lua("A", STATE))

    # 3: the game's pick is a finished game, the load is aimed at a save that isn't ("Continue co-op game") -> a plain load
    print("  ", lua("A", UNMARK))
    start("aimed away from a finished game", newest, other)
    s = settle()
    print("  ", s, "| asked:", asked())
    if "play=true" not in s:
        winshot.main(["", "A", "results/lap_aim_A.png"])
    check("aimed away from a finished game: loaded, in play", "play=true" in s and "menuLap=true" not in s, s)
    check("aimed away from a finished game: the aimed slot", f"slot={other} " in s, s)
    a = asked()
    check("aimed away from a finished game: asked about the loaded slot only, three times",
          a.count(f"({other})=0") == 3 and f"({newest})" not in a, a)
    time.sleep(6)
    check("afterwards the questions are the game's own again", lua("A", "return tostring(coop8_coopsave_lap_slot(%d))" % newest) == str(newest))
finally:
    print("  ", lua("A", UNMARK))
    lua("A", "if LA_RULE then coop8_coopsave_lap_slot, LA_RULE = LA_RULE, nil end coop8_coopsave_load_next(nil) return 1")
check("the marks are as they were", lua("A", UNMARK).strip() == "marked:")
check("saves unchanged", saves() == before)
sys.exit(done("TLAPAIM"))
