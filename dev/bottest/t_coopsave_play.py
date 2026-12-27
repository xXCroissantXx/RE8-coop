"""t_coopsave_play.py (dev test, two bots in play, linked; NOTHING IS WRITTEN: the save guard is on): the guest's co-op save.
    python -I t_coopsave_play.py
Slot 4 (the castle) stands in as A's co-op save with B: the list is replaced, the slot itself is real. Its things are told
apart by the kit's records: 4444 Lei in slot 4's, 1234 in A's own."""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hwlib import *  # noqa: F401,F403
import load_slot
from t_hostworld_menu_lib import FAKE, to_menu, join  # noqa: E402

KIT = "coop8_kit.txt", "coop8_kit_slot4.txt", "coop8_coopsaves.txt", "coop8_coopsaves_backup.txt", "coop8_coopsave_now.txt"
MONEY = "INV(sdk.get_managed_singleton('app.InventoryManager'))"
ST = "local C = coop8_coopsave return tostring(C.coop) .. ' ' .. tostring(C.slot) .. ' ' .. tostring(C.alone)"
SEEN = "local t = table.concat(SV.seen, ' | ') SV.seen = {} return t"
LIST = ("coop8_coopsave.list = { [4] = { host = '2', stamp = coop8_coopsave_stamps()[4], chapter = 'Chapter2_2', step = 1 } } "
        "fs.write('coop8_coopsaves.txt', coop8_coopsave_write_list(coop8_coopsave.list)) return 1")


def st():
    return lua("A", ST)


def record(name, n):
    """the kit's record as the weapons are now, with this Lei"""
    lua("A", "local r = coop8_kit_parse(fs.read(coop8_kit_own_file()) or '') or {} for _, s in pairs(r) do s.money = %d end "
             "fs.write('%s', coop8_kit_serialize(r)) return 1" % (n, name))


def home(slot="3"):
    """A in its own game, with its own 1234 Lei, B hosting"""
    load_slot.main("A", slot)
    lua("A", "BOT_WALK.follow2 = false return 1")
    time.sleep(4)
    lua("A", INV + MONEY + ":call('setMoney', 1234) return 1")
    time.sleep(4)


def hosting():
    """B is the host, whatever the two made of each other's loads (the real session decides it: coop8_join_force)"""
    lua("B", "coop8_join_force('host') coop8_join_state.role = 'host' return 1")


def autosave():
    lua("A", SEEN)
    lua("A", "local m = sdk.get_managed_singleton('app.SaveLoadFlowManager') return tostring(pcall(m.call, m, 'requestAutoSave'))")
    time.sleep(4)
    return lua("A", SEEN)


def restart():
    """a real death and the game over screen's Restart"""
    lua("A", SEEN)
    lua("A", "RT_GOD, RT_OFF, BOT_GOD_ON, coop8_revive_off = BOT_GOD_ON, coop8_revive_off, false, true coop8_revive.downed = false "
             "coop8_revive.allow_death, coop8_revive.allow_t = true, os.clock() sdk.get_managed_singleton('app.GameOverManager'):call('requestGameOver') return 1")
    until("A", "return tostring(B.game_over())", 40)
    time.sleep(3)
    s = info("A")["swaps"]
    lua("A", "return B.retry()")
    return s


def alive():
    lua("A", "BOT_GOD_ON, coop8_revive_off = RT_GOD, RT_OFF return 1")


before = saves()
files = {f: lua("A", f"return fs.read('{f}') and 'yes' or 'no'") for f in KIT}
lua("A", "CSP = {} for _, f in ipairs({ '%s' }) do CSP[f] = fs.read(f) or '' end return 1" % "', '".join(KIT))
try:
    print(lua("A", snip("sv_load.lua")), lua("A", snip("sv_probe.lua"))[:20])
    lua("B", "BOT_WALK.follow2 = false coop8_join_force('host') return 1")
    home()
    record("coop8_kit_slot4.txt", 4444)
    lua("A", LIST)
    check("in its own game", st() == "false nil nil", st())

    # 1. join in play
    lua("A", FAKE % "joined")
    lua("A", "coop8_join_state.role, coop8_join_state.phase = 'guest', nil return 1")
    lua("A", SEEN)
    time.sleep(2)
    hosting()
    s = info("A")["swaps"]
    print("asked:", lua("A", "return coop8_hostworld_load_now('Bot B')"))
    ok = into_play("A", swaps=s + 1)
    time.sleep(6)
    a, b = info("A"), info("B")
    got = lua("A", SEEN)
    check("in play, join: the host's world", ok and a["borrowed"], a)
    check("  our co-op save was read for it", "slot=4294967295 -> 4" in got or "slot=0 -> 4" in got or "slot=4 " in got + " ", got[:120])
    check("  where it saves", st() == "true 4 false", st())
    check("  the co-op save's Lei, not our own", a["money"] == 4444, a["money"])
    check("  at the host's place", ((a["x"] - b["x"]) ** 2 + (a["z"] - b["z"]) ** 2) ** .5 < 6)
    # in another host's session now, still in this world: theirs isn't a newer copy of it (their world would get these things)
    lua("A", (FAKE % "joined").replace('owner = "2"', 'owner = "3"'))
    time.sleep(2)
    lua("A", "coop8_hostworld.fresh_t = os.clock() - 1000 return 1")
    time.sleep(12)
    check("  another host now: their world isn't fetched over this one", lua("A", "return tostring(coop8_hostworld.text_host) .. ' ' .. tostring(coop8_hostworld.q)") == "2 nil", lua("A", "return tostring(coop8_hostworld.text_host)"))
    lua("A", FAKE % "joined")
    time.sleep(2)
    got = autosave()
    print("  an autosave there:", got[:90], "|", lua("A", "local l = coop8_coopsave.last return l and (tostring(l.slot) .. ' ' .. tostring(l.ok) .. ' ' .. tostring(l.why)) or 'nothing'"))
    check("  a checkpoint isn't aimed at our autosave", "slot=4" in got and "SaveViaStart slot=0" not in got, got[:160])
    lua("A", INV + MONEY + ":call('setMoney', 4500) return 1")
    time.sleep(4)

    # 2. our own game after it
    home_money = None
    load_slot.main("A", "3")
    lua("A", "BOT_WALK.follow2 = false return 1")
    time.sleep(6)
    a = info("A")
    check("our own game after it: our own Lei", not a["borrowed"] and a["money"] == 1234, a["money"])
    check("  saved as ever", st() == "false nil nil" and "SaveViaStart slot=0" in autosave(), st())

    # 3. from the main menu
    to_menu("A")
    lua("A", SEEN)
    s = info("A")["swaps"]
    hosting()
    join("host")
    ok = into_play("A", swaps=s + 1)
    time.sleep(6)
    a, got = info("A"), lua("A", SEEN)
    check("the main menu, joining: the host's world", ok and a["borrowed"], a)
    check("  with the co-op save", st() == "true 4 false", st() + " " + got[:100])
    check("  its Lei, with what was earned there", a["money"] == 4500, a["money"])

    # 4. Joining on "My own save", the co-op save being the newest one
    lua("A", "CSP_ST = coop8_coopsave_stamps coop8_coopsave_stamps = function() local t = CSP_ST() t[4] = t[0] + 10 return t end coop8_coopsave.list[4].stamp = coop8_coopsave_stamps()[4] return 1")
    to_menu("A")
    lua("A", SEEN)
    join("own")
    ok = into_play("A")
    time.sleep(6)
    a, got = info("A"), lua("A", SEEN)
    check("on our own save, the co-op one newer: our own", ok and not a["borrowed"] and st() == "false nil nil", st() + " " + got[:100])
    check("  our own Lei", a["money"] == 1234, a["money"])
    lua("A", "coop8_coopsave_stamps = CSP_ST coop8_join_world = 'host' return 1")
    lua("A", LIST)

    # 5. "Continue co-op game", no host
    to_menu("A")
    lua("A", FAKE % "none")
    time.sleep(1.5)
    lua("A", SEEN)
    print("the page:", lua("A", "local l = coop8_lobby_root_page().build()[1] return l.label .. ' ' .. tostring(l.value) .. ' ' .. l.hint"))
    lua("A", "coop8_lobby_root_page().build()[1].run() return 1")
    ok = into_play("A")
    lua("A", "BOT_WALK.follow2 = false return 1")
    time.sleep(6)
    a = info("A")
    check("Continue co-op game: our own copy of it", ok and not a["borrowed"] and st() == "true 4 true", st())
    check("  at slot 4's place", abs(a["x"] + 90.3) < 5 and abs(a["z"] + 17.7) < 5, f"{a['x']:.0f} {a['z']:.0f}")
    check("  its Lei", a["money"] == 4500, a["money"])
    got = autosave()
    check("  a checkpoint goes to slot 4", "SaveViaStart slot=4" in got and lua("A", "return tostring(coop8_coopsave.last.ok)") == "true", got[:160])

    # 6. a Restart there
    restart()
    ok = into_play("A")
    time.sleep(4)
    got = lua("A", SEEN)
    check("a Restart there: the co-op save again", ok and st() == "true 4 true", st() + " " + got[:80])
    alive()

    # 7. the game's own Continue
    to_menu("A")
    lua("A", SEEN)
    check("at the main menu: out of it", st() == "false nil nil", st())
    lua("A", "return tostring(coop8_gamemenu_call('main', 'onContinueDecide'))")
    ok = into_play("A")
    lua("A", "BOT_WALK.follow2 = false return 1")
    time.sleep(6)
    check("the game's own Continue: its newest save, our own", ok and st() == "false nil nil" and info("A")["money"] == 1234, st() + f" {info('A')['money']}")
finally:
    lua("A", "coop8_session_fake = nil coop8_join_world = 'host' if CSP_ST then coop8_coopsave_stamps = CSP_ST end "
             "for f, t in pairs(CSP) do fs.write(f, t) end coop8_coopsave.list = coop8_coopsave_parse(fs.read('coop8_coopsaves.txt')) "
             "coop8_kit.rec, coop8_kit.src, coop8_kit.player, coop8_kit.wanted = nil, nil, nil, false return 1")
lua("B", "coop8_join_force(nil) return 1")
check("saves unchanged", saves() == before)
sys.exit(done("TCP"))
