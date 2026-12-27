"""t_nosave_join.py (dev test, two bots in play, linked; NOTHING IS WRITTEN: the save guard is on): a guest (A) with no save at all.
    python -I t_nosave_join.py                (the pause menu's Restart: t_nosave_pause.py)
A's game is made to find no saves (snip/ns_hide.lua: what it reads back, not the disk), so its own menu has no Continue."""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hwlib import *  # noqa: F401,F403
import load_slot
from t_hostworld_menu_lib import FAKE, to_menu  # noqa: E402

LOGS = {"A": "C:/RE8-coop-test2/re2_framework_log.txt", "B": "C:/RE8-coop-test/re2_framework_log.txt"}
KIT = "coop8_kit.txt", "coop8_kit_runs.txt", "coop8_kit_slot4.txt", "coop8_coopsaves.txt", "coop8_coopsaves_backup.txt", "coop8_coopsave_now.txt", "coop8_coopsave_pending.txt"
NONE = "return tostring(coop8_coopsave_none())"
MSG = "return tostring(NJ_SAID)"
MONEY = INV + "INV(sdk.get_managed_singleton('app.InventoryManager')):call('setMoney', %d) return 1"
RECORDS = """local secs, list = coop8_hostworld_snapshot() local o, n = {}, 0
for _, s in ipairs(secs) do if s:get_type_definition():get_full_name() == 'app.GameRecordManager.SaveData' then n = n + 1 o[#o + 1] = s:get_field('UnlockWorks'):call('get_Count')
for _, u in ipairs(coop8_elements(s:get_field('UnlockWorks'):call('ToArray')) or {}) do for _, f in ipairs(u:get_type_definition():get_fields()) do
if not f:is_static() then o[#o + 1] = f:get_name() .. '=' .. tostring(f:get_data(u)) end end end end end
local r = #secs .. ' records, ' .. n .. ' of statistics, unlocks ' .. table.concat(o, ' ') list:call('Clear') return r"""
SEEN = "local t = table.concat(SV.seen, ' | ') SV.seen = {} return t"


def errors():
    return {c: sum("[coop8_" in l and "error" in l.lower() for l in open(p, encoding="utf-8", errors="replace")) for c, p in LOGS.items()}


def hosting():
    lua("B", "BOT_WALK.follow2 = false coop8_join_force('host') coop8_join_state.role = 'host' return 1")


def menu():
    ok = to_menu("A")
    lua("A", FAKE % "none")
    time.sleep(2)
    return ok


def join(tps, setting="host"):
    """the session picked from the list, its host playing: everything after it is the mod's"""
    hosting()
    lua("A", FAKE % "none")                             # (left the session, if it was in it)
    time.sleep(1.5)
    s = info("A")["swaps"]
    lua("A", "NJ_SAID = '' coop8_join_world = '%s' sdk.get_managed_singleton('app.GameRecordManager'):call('setTPSMode', %s) "
             "coop8_lobby_note_join('109775241000000001', 'Chapter 2-1') return 1" % (setting, "true" if tps else "false"))
    lua("A", FAKE % "joined")
    return s


def die():
    """down (a newer copy comes), then a real death; at the game over screen"""
    t = info("A")["text_t"]
    lua("A", "BOT_GOD_ON, coop8_revive_off = false, false return 1")
    time.sleep(2)
    lua("A", "sdk.get_managed_singleton('app.GameOverManager'):call('requestGameOver') return 1")
    until("A", f"return tostring((coop8_hostworld.text_t or 0) > {t or 0!r})", 30)
    time.sleep(1)
    lua("A", "coop8_send_event('gameover') coop8_revive.downed = false coop8_revive.allow_death, coop8_revive.allow_t = true, os.clock() "
             "sdk.get_managed_singleton('app.GameOverManager'):call('requestGameOver') return 1")
    ok = until("A", "return tostring(B.game_over())", 40)
    time.sleep(3)
    return ok


def landed(name, s, money=None, tps=None, secs=150):
    ok = into_play("A", secs, swaps=s + 1)
    lua("A", "BOT_WALK.follow2 = false BOT_GOD_ON, coop8_revive_off = true, false return 1")
    time.sleep(5)
    a, b = info("A"), info("B")
    d = ((a.get("x", 0) - b["x"]) ** 2 + (a.get("z", 0) - b["z"]) ** 2) ** .5
    check(name + ": in the host's world", ok and a["borrowed"] and a["swaps"] == s + 1, a.get("msg"))
    check("  at the host's place", d < 6, f"{d:.1f} m")
    if tps is not None:
        check("  the view", a.get("tps") == tps, a.get("tps"))
    if money is not None:
        check("  Lei", a["money"] == money, a["money"])
    return a


before, err0 = saves(), errors()
lua("A", "NJ = {} for _, f in ipairs({ '%s' }) do NJ[f] = fs.read(f) or '' end NJ_SAY = coop8_join_say NJ_SAID = '' "
         "coop8_join_say = function(t, ...) NJ_SAID = NJ_SAID .. ' / ' .. t return NJ_SAY(t, ...) end return 1" % "', '".join(KIT))
try:
    print(lua("A", snip("sv_load.lua"))[:40], lua("A", snip("sv_probe.lua"))[:20])
    lua("A", snip("ns_hide.lua"))
    lua("A", MONEY % 1234)                              # (A's own record says 1234 Lei: not to come along)
    time.sleep(4)
    lua("A", "NS_HIDE, NS_SHOW = true, nil return 1")
    host = info("B")["money"]
    check("the host has other Lei", host != 1234, host)
    check("A at the main menu", menu())
    check("A has no saves, B has", (lua("A", NONE), lua("B", NONE)) == ("true", "false"))

    # the world can't be had: told, still at the menu, nothing loaded
    lua("B", "HW_REFUSE = coop8_hostworld_refuse coop8_hostworld_refuse = function() return 'scene' end return 1")
    s = join(False)
    ok = until("A", "return tostring(NJ_SAID:find(\"Couldn't get Bot B's world: they're in a cutscene. Leave the session and join again.\", 1, true) ~= nil)", 100)
    lua("B", "coop8_hostworld_refuse = HW_REFUSE return 1")
    check("host in a scene: told", ok, lua("A", MSG)[-120:])
    time.sleep(5)
    a = info("A")
    check("  still at the menu", not a["borrowed"] and a["swaps"] == s and sp.wait_gui("A", "GUIMainMenu", 5))

    for tps in (False, True):
        if tps:
            check("A at the main menu again", menu())
            check("  its own game again", not info("A")["borrowed"])
        a = landed("joined in " + ("third" if tps else "first") + " person", join(tps, "own" if tps else "host"), host, tps)
        check("  no question, no Continue", "no save" not in lua("A", MSG) and "Continue" not in lua("A", MSG), lua("A", MSG)[:160])
        check("  told how to keep it", "Save at a typewriter to keep your progress." in lua("A", MSG))
        check("  a guest", until("A", "return tostring(coop8_join_role())", 90, "guest"))
        r = on_update("A", RECORDS)
        check("  statistics of its own", " 1 of statistics, unlocks 0" in r, r)

    # a Restart before any save
    lua("A", MONEY % 3333)
    time.sleep(3)
    check("game over", die())
    s = info("A")["swaps"]
    print("Restart:", lua("A", "return B.retry()"))
    landed("a Restart", s, 3333, True)
    check("game over again", die())
    s = info("A")["swaps"]
    # what "Reset scripts" leaves: the files only. No copy of the world, none of our things, the menu not seen, CoopNet's count not read
    print("kept on the disk:", lua("A", "local W = coop8_hostworld W.borrowed, W.nosave = coop8_hostworld_state(fs.read('coop8_hostworld.txt')) "
              "W.text, W.mine, coop8_menu_save_seen, NJ_DISK, coop8_coopsave_disk = nil, nil, nil, coop8_coopsave_disk, function() return nil end "
              "return tostring(W.borrowed) .. ' ' .. tostring(W.nosave)"))
    lua("A", "return B.retry()")
    landed("a Restart after Reset scripts", s, 3333, True)
    check("  still no saves", lua("A", NONE) == "true")
    # saving
    lua("A", SEEN)
    lua("A", "local m = sdk.get_managed_singleton('app.SaveLoadFlowManager') return tostring(pcall(m.call, m, 'requestAutoSave'))")
    time.sleep(4)
    check("a checkpoint before it: not saved", lua("A", "local l = coop8_coopsave.last return l.slot .. ' ' .. tostring(l.ok)") == "0 false")
    check("a typewriter: an empty slot can be picked", lua("A", "return tostring(coop8_coopsave_refused(5))") == "false")
    r = lua("A", "local ok = coop8_coopsave_may_write(5) local p = coop8_coopsave.pending coop8_coopsave.pending = nil fs.write('coop8_coopsave_pending.txt', '') "
                 "return tostring(ok) .. ' ' .. tostring(p and p.slot) .. ' ' .. tostring(p and p.host) .. ' ' .. tostring(p and p.chapter)")
    check("  and is written", r == "true 5 2 Chapter2_1", r)
    # the same with the game's own save on its way (the save guard stops it at the last step, after ours)
    lua("A", SEEN)
    on_update("A", "sdk.find_type_definition('app.SaveLoadHelper'):get_method('StartSaveAuto(System.Object, System.Int32, System.Boolean)'):call(nil, nil, 5, false) return 1")
    time.sleep(4)
    r = lua("A", "local l = coop8_coopsave.last coop8_coopsave.pending = nil fs.write('coop8_coopsave_pending.txt', '') return tostring(l.slot) .. ' ' .. tostring(l.ok) .. ' ' .. tostring(l.why)")
    check("  a real save to it goes through", r.startswith("5 true"), r + " | " + lua("A", SEEN)[:160])

    # from the first save on everything is the ordinary way (slot 4, a real one, stands in for it)
    lua("A", "coop8_coopsave_disk = NJ_DISK or coop8_coopsave_disk NS_SHOW = 4 coop8_coopsave.list = { [4] = { host = '2', stamp = coop8_coopsave_stamps()[4], chapter = 'Chapter2_1', step = 1 } } coop8_coopsave.slot = 4 return 1")
    check("saved: no longer a player without saves", lua("A", NONE) == "false")
    check("game over, saved", die())
    s = info("A")["swaps"]
    lua("A", SEEN)
    lua("A", "return B.retry()")
    landed("a Restart once saved", s)
    r = lua("A", SEEN)
    check("  the game's own, from that slot", "StartLoad" in r and "4" in r, r[:160])

    # in play in a new game that was never saved
    lua("A", "NS_HIDE, NS_SHOW, coop8_coopsave.list = false, nil, {} coop8_session_fake = nil return 1")
    load_slot.main("A", "3")
    lua("A", "BOT_WALK.follow2 = false return 1")
    time.sleep(4)
    lua("A", MONEY % 1234)
    time.sleep(4)
    lua("A", "NS_HIDE, coop8_menu_save_seen = true, false return 1")
    hosting()
    lua("A", "coop8_join_force('joiner') return 1")
    s = info("A")["swaps"]
    print("asked:", lua("A", "return tostring(coop8_hostworld_load_now('Bot B'))"))
    landed("in play with no save", s, 1234)
finally:
    lua("A", "NS_HIDE, NS_SHOW = false, nil coop8_coopsave_disk = NJ_DISK or coop8_coopsave_disk coop8_join_force(nil) coop8_session_fake = nil coop8_join_world = 'host' coop8_join_say = NJ_SAY "
             "for f, t in pairs(NJ) do fs.write(f, t) end coop8_coopsave.list = coop8_coopsave_parse(fs.read('coop8_coopsaves.txt')) "
             "coop8_kit.rec, coop8_kit.src, coop8_kit.player, coop8_kit.wanted = nil, nil, nil, false return 1")
    lua("B", "coop8_join_force(nil) return 1")
check("no script errors", errors() == err0, errors())
check("saves unchanged", saves() == before)
sys.exit(done("TNJ"))
