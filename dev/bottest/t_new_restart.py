"""t_new_restart.py (dev test, 2026-12-22): a guest who followed the host's New Game dies, or picks Restart, before the first save there.
The game's own Restart reads the newest save: the guest's own old one, out of the co-op game (with no saves at all it hung). Bot B
hosts, bot A is the guest, both from the main menu (stand-in sessions). "rose": the same in Shadows of Rose (4-player copy).
1. both in the host's new game; A dies and picks Restart: A stands in the host's world again;
2. an empty slot can be saved in there (a typewriter), our own saves can't;
3. a second Restart, now in the borrowed world, works too;  4. the saves are unchanged.
    python -I t_new_restart.py [rose]"""
import sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
import ch_start  # noqa: E402
import start_pair as sp  # noqa: E402
from hwlib import *  # noqa: E402,F401,F403
from t_auto_new import CASUAL, FAKE, UNSTICK  # noqa: E402
ROSE = "rose" in sys.argv
FIRST = "Chapter10_0" if ROSE else "Chapter1"
OVER = "app.GUICh10GameOver" if ROSE else "app.GUIGameOver"
DIE = ("RT_GOD, RT_OFF, BOT_GOD_ON, coop8_revive_off = BOT_GOD_ON, coop8_revive_off, false, true coop8_revive.downed = false "
       "coop8_revive.allow_death, coop8_revive.allow_t = true, os.clock() sdk.get_managed_singleton('app.GameOverManager'):call('requestGameOver') return 1")
AT = "return tostring(coop8_current_chapter())"
SPOT = ("local p = sdk.get_managed_singleton('app.PropsManager'):get_field('<Player>k__BackingField'):call('get_Transform'):call('get_Position') "
        "return string.format('%.2f %.2f %.2f', p.x, p.y, p.z)")


def till(c, code, want, secs, every=0.5):
    end, r = time.time() + secs, None
    while time.time() < end:
        r = lua(c, code)
        if want(r):
            return r
        time.sleep(every)
    return r


def near():
    try:
        a, b = ([float(x) for x in lua(c, SPOT).split()] for c in "AB")
    except ValueError as e:
        return 1e9, str(e), ""
    return sum((x - y) ** 2 for x, y in zip(a, b)) ** 0.5, a, b


def restart(what):
    n = int(lua("A", "return tostring(coop8_hostworld.swaps)"))
    lua("A", "NR_SKIP = nil if not NR then NR = coop8_hostworld_on_retry coop8_hostworld_on_retry = function() local r = NR() NR_SKIP = r return r end end return 1")
    lua("A", DIE)
    time.sleep(8)
    for _ in range(12):                                    # (the screen's own Restart, once it is there)
        said = sp.gui_call("A", OVER, "onRestart")[:120]
        time.sleep(1)
        skipped = lua("A", "return tostring(NR_SKIP)")
        if skipped != "nil":
            break
    print("   ", said, "skipped the game's own:", skipped, flush=True)
    lua("A", "BOT_GOD_ON, coop8_revive_off = RT_GOD, RT_OFF return 1")
    ok = into_play("A", 180, n + 1)
    time.sleep(3)
    check(f"{what}: in the host's world", ok and lua("A", AT) == lua("B", AT) == FIRST, (ok, lua("A", AT), lua("B", AT)))
    d = near()
    check(f"{what}: where the host is", d[0] < 6, d)
    check(f"{what}: a co-op world", lua("A", "return tostring(coop8_hostworld.borrowed) .. ' ' .. tostring(coop8_coopsave.coop)") == "true true")


def main():
    global FIRST
    before = saves()
    for c in "AB":
        lua(c, "coop8_session_fake = nil BOT_WALK = BOT_WALK or {} BOT_WALK.on, BOT_WALK.follow2, BOT_FOLLOW = false, false, false return 1")
        lua(c, UNSTICK)
    print("menus:", ch_start.menu("A"), ch_start.menu("B"), flush=True)
    time.sleep(3)
    lua("B", FAKE % ("hosting", "2", "Bot B", "1", "hosting"))
    lua("A", FAKE % ("joined", "2", "Bot B", "2", "joined"))
    time.sleep(3)
    lua("A", "coop8_lobby_set_ready(true) return 1")
    if ROSE:
        lua("B", "for _, l in ipairs(coop8_lobby_start_lines('main')) do if l.label:find('Rose') then l.run() end end return 1")
        till("B", "return tostring(coop8_rose_menu())", lambda r: r == "true", 60)
        time.sleep(3)
        lua("B", f"sdk.get_managed_singleton('app.Ch10GameRecordManager'):call('setDifficulty', {CASUAL}, false) return 1")
        lua("B", "sdk.get_managed_singleton('app.SceneTransitionManager'):call('requestNewGameJumpCh10', 'Chapter10_0', true) return 1")
    else:
        sp.gui_call("B", "app.GUIMainMenu", "onNewGame")
        time.sleep(3)
        lua("B", f"sdk.get_managed_singleton('app.GameRecordManager'):call('setDifficulty', {CASUAL}, false) return 1")
        sp.gui_call("B", "app.GUIMainMenu", "onDecideDifficulty")
        time.sleep(1)
        lua("B", UNSTICK)
    time.sleep(5)
    ok = [into_play(c, 200) for c in "BA"]
    check("both in the host's new game", all(ok) and lua("A", AT) == lua("B", AT) == FIRST, (ok, lua("A", AT), lua("B", AT)))
    # the host is out of the opening scene, so that its world can be sent
    till("B", "return tostring(coop8_settled(os.clock()) and not coop8_event_running(os.clock()))", lambda r: r == "true", 120)
    if ROSE:                                               # (her prologue is one long scene: both go on into Chapter10_1 by themselves)
        FIRST = "Chapter10_1"
        for c in "AB":
            print("   ", c, till(c, "return tostring(coop8_in_play() and coop8_settled(os.clock()) and not coop8_event_running(os.clock()) and coop8_current_chapter())", lambda r: r == FIRST, 200))
    slot = 42 if ROSE else 20
    lua("A", "NR_SAY = coop8_join_say coop8_join_say = function() end return 1")
    st = lua("A", f"local s = coop8_coopsave_stamps({slot}) return tostring(s and s[{slot}]) .. ' ' .. tostring(coop8_coopsave_refused({slot})) .. ' ' .. tostring(coop8_coopsave_refused(41)) .. ' ' .. tostring(coop8_coopsave.slot)")
    lua("A", "coop8_join_say = NR_SAY return 1")
    check(f"an empty slot ({slot}) can be saved in", st.startswith("nil false"), st)
    restart("Restart in the new game")
    restart("Restart again")
    for c in "AB":
        lua(c, "coop8_session_fake = nil return 1")
    check("saves unchanged", saves() == before)
    return done("TNR")


if __name__ == "__main__":
    sys.exit(main())
