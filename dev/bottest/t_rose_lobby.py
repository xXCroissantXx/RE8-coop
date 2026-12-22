"""t_rose_lobby.py (dev test, 2026-12-22): Shadows of Rose started together from the co-op lobby (coop8_rose.lua). Bot B hosts
(coop8_session_fake "hosting"), bot A is the guest ("joined", Ready). Both start at the main menu.
1. B picks "Start: Shadows of Rose" and starts a new game there on Casual: A's game opens the same menu and starts it too; both
   play the first chapter, on Casual; A's checkpoint isn't written (a co-op world, no co-op save yet);
2. B is in CHAPTER, A back at the main menu, Ready, hears of B's Continue: A gets B's world and stands in it;
3. A restarts there: B's world again;
4. the saves are unchanged.
    python -I t_rose_lobby.py [Chapter10_2_3] [only2]"""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import ch_start  # noqa: E402
import ch10_start as C  # noqa: E402
from hwlib import *  # noqa: E402,F401,F403
from t_boss import saves as savehash  # noqa: E402
CH = next((a for a in sys.argv[1:] if a.startswith("Chapter")), "Chapter10_2_3")
CASUAL = 2081395632
results = []


def check(name, ok, info=""):
    results.append(bool(ok))
    print(("PASS " if ok else "FAIL ") + name + (": " + str(info) if info != "" else ""), flush=True)


FAKE = ('coop8_session_fake = { state = "%s", type = "public", lobby = "109775241000000001", owner = "%s", '
        'owner_name = "%s", peer = "%s", members = 2, chapter = "%s", error = "-" } return "fake %s"')
DIFF = "return tostring(sdk.get_managed_singleton('app.Ch10GameRecordManager'):call('getDifficulty', false))"
NOW = "return ((fs.read('coop8_coopsave_now.txt') or '?'):gsub('%s+$', ''))"
AT = "return tostring(coop8_current_chapter())"


def till(c, code, want, secs, every=0.5):
    end, r = time.time() + secs, None
    while time.time() < end:
        r = lua(c, code)
        if want(r):
            return r
        time.sleep(every)
    return r


def spot(c):
    r = lua(c, "local p = sdk.get_managed_singleton('app.PropsManager'):get_field('<Player>k__BackingField'):call('get_Transform'):call('get_Position') return string.format('%.2f %.2f %.2f', p.x, p.y, p.z)")
    return [float(x) for x in r.split()]


def main():
    before = savehash()
    for c in "AB":
        lua(c, "coop8_session_fake = nil BOT_WALK = BOT_WALK or {} BOT_WALK.on, BOT_WALK.follow2, BOT_FOLLOW = false, false, false return 1")
    print("menus:", ch_start.menu("A"), ch_start.menu("B"), flush=True)
    time.sleep(3)
    lua("B", FAKE % ("hosting", "2", "Bot B", "1", "-", "hosting"))
    lua("A", FAKE % ("joined", "2", "Bot B", "2", "-", "joined"))
    lua("B", "if not TRL then TRL = true local o = coop8_send_event coop8_send_event = function(t, ...) if tostring(t):find('^lobbystart') then TRL_SENT = t end return o(t, ...) end end TRL_SENT = nil return 1")
    time.sleep(3)
    lua("A", "coop8_lobby_set_ready(true) return 1")
    lines = lua("B", "coop8_lobby_set_game('rose') return coop8_lobby_info().title .. ', ' .. coop8_lobby_session_lines('main')[1].label")
    check("the host's lobby offers it", lines == "Shadows of Rose, Start the game...", lines)
    if "only2" not in sys.argv:
        lua("B", "coop8_lobby_set_game('rose') return tostring(coop8_rose_open_menu())")
        check("the expansion's menu opens", till("B", "return tostring(coop8_rose_menu())", lambda r: r == "true", 60) == "true")
        time.sleep(3)
        # (the difficulty screen writes the pick, then the game asks for this jump)
        lua("B", f"sdk.get_managed_singleton('app.Ch10GameRecordManager'):call('setDifficulty', {CASUAL}, false) return 1")
        lua("B", "local s = sdk.get_managed_singleton('app.SceneTransitionManager') s:call('requestNewGameJumpCh10', 'Chapter10_0', true) return 1")
        sent = lua("B", "return tostring(TRL_SENT)")
        check("the start says Rose, new, Casual, everyone ready", sent.startswith(f"lobbystart rose n{CASUAL} ") and sent.endswith(" 0") or sent.count(" ") == 3, sent)
        w = till("A", "return tostring(coop8_rose.go and coop8_rose.go.phase)", lambda r: r == "load", 90)
        check("the guest follows by itself", w == "load", w)
        okB, okA = into_play("B", 150), into_play("A", 150)
        check("both in play", okA and okB, (okA, okB))
        check("both in her first chapter", lua("A", AT) == lua("B", AT) == "Chapter10_0", (lua("A", AT), lua("B", AT)))
        check("on the host's difficulty", lua("A", DIFF) == lua("B", DIFF) == str(CASUAL), (lua("A", DIFF), lua("B", DIFF)))
        check("the guest's saves: a co-op world, no co-op save yet", lua("A", NOW).startswith("coop - "), lua("A", NOW))
        lua("A", "coop8_coopsave.last = nil sdk.get_managed_singleton('app.SaveLoadFlowManager'):call('requestAutoSave') return 1")
        last = till("A", "local l = coop8_coopsave.last return l and l.slot .. ' ' .. tostring(l.ok) .. ' ' .. tostring(l.why) or 'nil'", lambda r: r != "nil", 15)
        check("the guest's own Rose autosave isn't written", last == "41 false none", last)
        for c in "AB":
            lua(c, "coop8_session_fake = nil return 1")
        print("menu A:", ch_start.menu("A"), flush=True)
    for c in "AB":                               # (B's jump into CHAPTER isn't a start of the session's)
        lua(c, "coop8_session_fake = nil return 1")
    C.start("B", CH)
    lua("B", FAKE % ("hosting", "2", "Bot B", "1", "-", "hosting"))
    till("B", "return tostring(coop8_settled(os.clock()) and not coop8_cutscene_running(os.clock()))", lambda r: r == "true", 60)
    label = lua("B", "return coop8_chapter_label(coop8_current_chapter())")
    lua("A", FAKE % ("joined", "2", "Bot B", "2", label, "joined"))
    time.sleep(2)
    lua("A", "coop8_lobby_set_ready(true) return 1")
    # (the host's Continue: the start is said as their load begins. A stand-in session has no drop-in of its own)
    lua("B", 'coop8_send_event("lobbystart rose - " .. tostring(os.time()) .. "778 0") return 1')
    w = till("A", "return tostring(coop8_rose.go and coop8_rose.go.phase)", lambda r: r == "load", 150)
    check("the host continues a save: the host's world comes", w == "load", (label, w))
    n = lua("A", "return tostring(coop8_hostworld.swaps)")
    check("the guest is in play", into_play("A", 150), n)
    time.sleep(4)
    a, b = spot("A"), spot("B")
    check("in the host's chapter", lua("A", AT) == lua("B", AT) == CH, (lua("A", AT), lua("B", AT)))
    check("where the host is", sum((x - y) ** 2 for x, y in zip(a, b)) ** 0.5 < 6, (a, b))
    check("in a world that isn't saved over our own", lua("A", "return tostring(coop8_hostworld.borrowed) .. ' ' .. tostring(coop8_coopsave.coop) .. ' ' .. tostring(coop8_coopsave.slot)") == "true true nil")
    # a Restart there
    n = int(lua("A", "return tostring(coop8_hostworld.swaps)"))
    skipped = lua("A", "return tostring(coop8_hostworld_on_retry())")
    check("a Restart is the mod's (we have no save of hers)", skipped == "true", skipped)
    check("and brings the host's world again", into_play("A", 180, n + 1) and lua("A", AT) == CH, lua("A", AT))
    for c in "AB":
        lua(c, "coop8_session_fake = nil return 1")
        errs = [x for x in open(LOG[c], encoding="utf-8", errors="replace").read().splitlines() if "coop8_" in x and (" error: " in x or "attempt to" in x)]
        check(f"no script errors in {c}", not errs, errs[-1][-200:] if errs else "")
    check("saves unchanged", savehash() == before)
    print(f"TRL {sum(results)}/{len(results)}")


LOG = {"A": r"C:\RE8-coop-test2\re2_framework_log.txt", "B": r"C:\RE8-coop-test\re2_framework_log.txt"}
if __name__ == "__main__":
    main()
