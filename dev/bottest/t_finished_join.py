"""t_finished_join.py (dev test, two bots, linked; NOTHING IS WRITTEN: the save guard is on): a guest (A) who has finished the game.
The game starts a New Game+ from a save made after the credits (GameRecordManager.canLapNewGame(slot): SystemSaveData's
SaveConvertUnits[slot].JustAfter), instead of loading it. Here every slot of A gets that mark, in memory only, and A joins the
host's (B's) world from the main menu, then dies there and presses Restart. Then its own save: the game's own rule must still hold.
    python -I t_finished_join.py [off]      (off: without the mod's rule, to see the game's own: fails; start the copies anew after it)"""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hwlib import *  # noqa: F401,F403
import ch_start, load_slot, winshot
from t_hostworld_menu_lib import to_menu, join

MARK = """local l = sdk.get_managed_singleton('app.GameRecordManager'):get_field('SystemSaveDataInstance'):get_field('SaveConvertUnits')
FJ = FJ or {}
for i, u in ipairs(coop8_elements(l)) do
    if %s then if FJ[i] == nil then FJ[i] = u:get_field('JustAfter') end u:set_field('JustAfter', true)
    elseif FJ[i] ~= nil then u:set_field('JustAfter', FJ[i]) FJ[i] = nil end
end
return tostring(sdk.get_managed_singleton('app.GameRecordManager'):call('canLapNewGame', 0))"""
LAP = "return tostring(sdk.get_managed_singleton('app.GameRecordManager'):call('canLapNewGame', 0))"


def there(name, ok, s0):
    a, b = info("A"), info("B")
    if not check(name + ": in the host's world", ok and a.get("borrowed") and a["swaps"] == s0 + 1, {k: a.get(k) for k in ("play", "borrowed", "chapter", "swaps", "msg")}):
        print("   ", ch_start.state("A"), sp.gui_list("A").replace("\n", " ")[:300])
        winshot.main(["", "A", "results/finished_A.png"])
        return
    check(name + ": the host's chapter", a["chapter"] == b["chapter"], (a["chapter"], b["chapter"]))
    d = ((a["x"] - b["x"]) ** 2 + (a["z"] - b["z"]) ** 2) ** .5
    check(name + ": at the host's place", d < 6, f"{d:.1f} m")


before = saves()
lua("B", "coop8_join_force(nil) return 1")
load_slot.main("B", "3")
lua("B", "BOT_WALK = BOT_WALK or {} BOT_WALK.follow2, BOT_WALK.on = false, false coop8_join_force('host') coop8_join_state.role = 'host' return 1")
load_slot.main("A", "3")             # (a screen left open over the main menu would hold the join back)
lua("A", "BOT_WALK = BOT_WALK or {} BOT_WALK.follow2, BOT_WALK.on = false, false return 1")
try:
    check("A at the main menu", to_menu("A"))
    check("its saves are finished games", lua("A", MARK % "true") == "true")
    if "off" in sys.argv[1:]:
        lua("A", "FJ_RULE = coop8_hostworld_no_lap coop8_hostworld_no_lap = function() return false end return 1")
    print("   open over the menu before it:", [g for g in sp.gui_list("A").split() if "Difficulty" in g or "EndCredit" in g])
    s0 = info("A")["swaps"]
    lua("A", snip("cc_trace.lua"))
    join("host")
    there("joining", into_play("A", 150, swaps=s0 + 1), s0)
    print("   asked:", lua("A", "return table.concat(CCT.log, ', ')"))
    lua("A", "BOT_WALK = BOT_WALK or {} BOT_WALK.follow2 = false return 1")
    if info("A").get("borrowed"):
        check("still marked", lua("A", MARK % "true") == "true")
        lua("A", "BOT_GOD_ON, coop8_revive_off = false, true return 1"); time.sleep(3)
        s0 = info("A")["swaps"]
        lua("A", "coop8_revive.downed = false coop8_revive.allow_death, coop8_revive.allow_t = true, os.clock() "
                 "sdk.get_managed_singleton('app.GameOverManager'):call('requestGameOver') return 1")
        check("the game over screen", until("A", "return tostring(B.game_over())", 40)); time.sleep(3)
        lua("A", "return B.retry()")
        there("Restart", into_play("A", 150, swaps=s0 + 1), s0)
    to_menu("A")
    time.sleep(3)
    check("back at the main menu: the game's own rule for its own saves", lua("A", LAP) == "true")
finally:
    lua("A", MARK % "false")
    lua("A", "if FJ_RULE then coop8_hostworld_no_lap, FJ_RULE = FJ_RULE, nil end return 1")
    lua("A", "coop8_revive_off = false coop8_session_fake = nil coop8_join_world = 'host' coop8_join_force(nil) return 1")
    lua("B", "coop8_join_force(nil) return 1")
check("the marks are as they were", lua("A", LAP) == "false")
check("saves unchanged", saves() == before)
sys.exit(done("TFINISHED"))
