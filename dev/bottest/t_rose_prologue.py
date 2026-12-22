"""t_rose_prologue.py (dev only, 2026-12-22): Shadows of Rose's prologue in both games, started together: does the guest get on into
Chapter10_1 like the host? Prints where each is every 10 s.   python -I t_rose_prologue.py [seconds]"""
import sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
import ch_start  # noqa: E402
from hwlib import *  # noqa: E402,F401,F403
from t_auto_new import CASUAL, FAKE  # noqa: E402
from t_new_restart import till  # noqa: E402
SEE = """return tostring(coop8_current_chapter()) .. ' play ' .. tostring(coop8_in_play()) .. ' scene ' .. tostring(coop8_event_running(os.clock()))
 .. ' phase ' .. tostring(coop8_join_state.phase) .. ' role ' .. tostring(coop8_join_role()) .. ' msg ' .. tostring(coop8_join_state.msg)"""


def main():
    for c in "AB":
        lua(c, "coop8_session_fake = nil return 1")
    print("menus:", ch_start.menu("A"), ch_start.menu("B"), flush=True)
    time.sleep(3)
    lua("B", FAKE % ("hosting", "2", "Bot B", "1", "hosting"))
    lua("A", FAKE % ("joined", "2", "Bot B", "2", "joined"))
    time.sleep(3)
    lua("A", "coop8_lobby_set_ready(true) return 1")
    lua("B", "coop8_lobby_set_game('rose') return tostring(coop8_rose_open_menu())")
    till("B", "return tostring(coop8_rose_menu())", lambda r: r == "true", 60)
    time.sleep(3)
    lua("B", f"sdk.get_managed_singleton('app.Ch10GameRecordManager'):call('setDifficulty', {CASUAL}, false) return 1")
    lua("B", "sdk.get_managed_singleton('app.SceneTransitionManager'):call('requestNewGameJumpCh10', 'Chapter10_0', true) return 1")
    time.sleep(5)
    print([into_play(c, 200) for c in "BA"], flush=True)
    t0, last = time.time(), None
    while time.time() - t0 < int(sys.argv[1] if len(sys.argv) > 1 else 400):
        r = {c: lua(c, SEE)[:170] for c in "AB"}
        if r != last:
            print("%3d" % (time.time() - t0), *("%s: %s" % x for x in r.items()), sep="\n    ", flush=True)
        last = r
        if all(x.startswith("Chapter10_1 play true scene false") for x in r.values()):
            break
        time.sleep(2)
    check("both came through the prologue into Chapter10_1", all(x.startswith("Chapter10_1 play true") for x in r.values()), r)
    done("ROSE_PROLOGUE")


if __name__ == "__main__":
    main()
