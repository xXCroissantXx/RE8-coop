"""soak_lib.py (dev only): shared by t_nosave_soak.py and t_chapter_story.py: the host (B) in any chapter, the guest (A, whose game is made
to find no saves: snip/ns_hide.lua) in its world by the three ways there are, and what is checked there."""
import os, re, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hwlib import *  # noqa: F401,F403
import ch_start, load_slot
from t_hostworld_menu_lib import FAKE, to_menu

TPS = "tps" in sys.argv[1:]
LOGS = {"A": "C:/RE8-coop-test2/re2_framework_log.txt", "B": "C:/RE8-coop-test/re2_framework_log.txt"}
KIT = "coop8_kit.txt", "coop8_kit_runs.txt", "coop8_kit_slot4.txt", "coop8_coopsaves.txt", "coop8_coopsaves_backup.txt", "coop8_coopsave_now.txt", "coop8_coopsave_pending.txt"
ROOM = {"Chapter2_2", "Chapter2_3", "Chapter2_4", "Chapter2_5", "Chapter2_6", "Chapter2_7"}
BAG = "return tostring(sdk.get_managed_singleton('app.InventoryManager'):call('getActiveInventoryName'):get_field('V'))"
MONEY = INV + "INV(sdk.get_managed_singleton('app.InventoryManager')):call('setMoney', %d) return 1"
bad = []


def need(r, what, ok, detail=""):
    if not ok:
        bad.append(f"round {r}: {what} {detail}")
        print("   BAD", what, detail, flush=True)
    return ok


def errors():
    return {c: sum("[coop8_" in l and "error" in l.lower() for l in open(p, encoding="utf-8", errors="replace")) for c, p in LOGS.items()}


def mem():
    out, pids = [], sp.copy_pids()
    for c in "AB":
        r = os.popen(f'tasklist /fi "PID eq {pids.get(c)}" /fo csv /nh').read().strip().split('","')[-1]
        out.append(f"{c} {int(''.join(x for x in r if x.isdigit()) or 0) // 1024} MB lua " + lua(c, "return math.floor(collectgarbage('count') / 1024)"))
    return ", ".join(out)


def host_to(ch, room=True):
    """room: on into the chapter's own rooms (its first step sent on: the last one's, 2_7, ends the chapter)"""
    lua("B", "coop8_join_force(nil) return 1")
    if ch.startswith("slot"):
        load_slot.main("B", ch[4:])
    else:
        if not ch_start.start("B", ch):
            return False
        ch_start.past_scenes("B")
        if room and ch in ROOM:
            lua("B", open(os.path.join(HERE, "story_lib.lua"), encoding="utf-8").read())
            f = re.search(r"(c0\d_\d_Main)=0", ch_start.state("B").get("flows", ""))
            if f:
                lua("B", f'return SR.send_next("{f.group(1)}")'); time.sleep(4); ch_start.past_scenes("B", 60)
            print("   host at", ch_start.to_a_room("B"), flush=True)
    lua("B", "BOT_WALK = BOT_WALK or {} BOT_WALK.follow2, BOT_WALK.on = false, false coop8_join_force('host') coop8_join_state.role = 'host' return 1")
    time.sleep(6)
    return True


def follow(way, r):
    s = info("A")["swaps"]
    if way == "menu":
        need(r, "to the main menu", to_menu("A"))
        lua("A", FAKE % "none"); time.sleep(2)
        s = info("A")["swaps"]
        lua("A", "coop8_join_world = 'host' sdk.get_managed_singleton('app.GameRecordManager'):call('setTPSMode', %s) "
                 "coop8_lobby_note_join('109775241000000001', 'Chapter 2-1') return 1" % ("true" if TPS else "false"))
        lua("A", FAKE % "joined")
    elif way == "restart":
        t = info("A")["text_t"]
        lua("A", "BOT_GOD_ON, coop8_revive_off = false, false return 1"); time.sleep(2)
        lua("A", "sdk.get_managed_singleton('app.GameOverManager'):call('requestGameOver') return 1")
        need(r, "a newer copy while down", until("A", f"return tostring((coop8_hostworld.text_t or 0) > {t or 0!r})", 40), lua("A", "return tostring(NJ_SAID)")[-120:])
        time.sleep(1)
        lua("A", "coop8_send_event('gameover') coop8_revive.downed = false coop8_revive.allow_death, coop8_revive.allow_t = true, os.clock() "
                 "sdk.get_managed_singleton('app.GameOverManager'):call('requestGameOver') return 1")
        need(r, "the game over screen", until("A", "return tostring(B.game_over())", 40)); time.sleep(3)
        s = info("A")["swaps"]
        for _ in range(3):                                   # (2026-12-17: a press that never reached the game looked like a failed Restart)
            if lua("A", "return B.retry()") == "restart asked" and until("A", "return tostring(coop8_hostworld.retry_t ~= nil or coop8_hostworld.swaps > %d)" % s, 4):
                break
            print("   Restart: pressed again", flush=True)
    else:
        asked = lua("A", "return tostring(coop8_hostworld_load_now('Bot B'))")
        need(r, "F9 can ask", asked == "true", asked)
    return s


def checkpoint(r, where):
    lua("A", "CSK.w = {} local m = sdk.get_managed_singleton('app.SaveLoadFlowManager') return tostring(pcall(m.call, m, 'requestAutoSave'))")
    time.sleep(4)
    w = lua("A", "return table.concat(CSK.w, ',')")
    need(r, "a checkpoint isn't written, " + where, "true" not in w, w)
    return w


def watch():
    """A says what it tells the player (NJ_SAID) and which saves were asked for (CSK.w); its files are kept for give_back"""
    lua("A", "NJ = {} for _, f in ipairs({ '%s' }) do NJ[f] = fs.read(f) or '' end NJ_SAY = coop8_join_say NJ_SAID = '' "
             "coop8_join_say = function(t, ...) NJ_SAID = NJ_SAID .. ' / ' .. t return NJ_SAY(t, ...) end CSK = { w = {} } CSK_GATE = coop8_coopsave_may_write "
             "coop8_coopsave_may_write = function(slot) local ok = CSK_GATE(slot) CSK.w[#CSK.w + 1] = tostring(slot) .. ' ' .. tostring(ok) return ok end return 1" % "', '".join(KIT))
    for c in "AB":
        lua(c, snip("title_trace.lua"))
    lua("A", snip("ns_hide.lua"))
    lua("A", "NS_HIDE, NS_SHOW = true, nil return 1")


def give_back():
    lua("A", "NS_HIDE, NS_SHOW = false, nil coop8_coopsave_may_write = CSK_GATE coop8_join_force(nil) coop8_session_fake = nil coop8_join_say = NJ_SAY "
             "for f, t in pairs(NJ) do fs.write(f, t) end coop8_coopsave.list = coop8_coopsave_parse(fs.read('coop8_coopsaves.txt')) "
             "coop8_kit.rec, coop8_kit.src, coop8_kit.player, coop8_kit.wanted = nil, nil, nil, false return 1")
    lua("B", "coop8_join_force(nil) return 1")
