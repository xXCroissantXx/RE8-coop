"""t_opening.py (dev only, 2026-12-22): a New Game started from the lobby, followed by the guest: do both games' stories run through
the opening the same way (scenes played once, by each game's own story; none cut short)?   python -I t_opening.py [seconds]"""
import sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
import ch_start  # noqa: E402
import start_pair as sp  # noqa: E402
from hwlib import *  # noqa: E402,F401,F403
from t_auto_new import CASUAL, FAKE, UNSTICK  # noqa: E402
SEE = """local o = {} for f, n in pairs(coop8_story_flows() or {}) do o[#o+1] = f .. '=' .. tostring(n) end table.sort(o)
local p = coop8_my_pos and coop8_my_pos()
return tostring(coop8_current_chapter()) .. ' play ' .. tostring(coop8_in_play()) .. ' [' .. tostring(coop8_story_cut_now and coop8_story_cut_now()) .. '] ' .. table.concat(o, ' ')
 .. ' | ' .. tostring(coop8_join_state.phase) .. ' ' .. tostring(coop8_join_role())"""


def main():
    before = saves()
    for c in "AB":
        lua(c, "coop8_session_fake = nil return 1")
    lua("A", UNSTICK), lua("B", UNSTICK)
    print("menus:", ch_start.menu("A"), ch_start.menu("B"), flush=True)
    time.sleep(3)
    lua("B", FAKE % ("hosting", "2", "Bot B", "1", "hosting"))
    lua("A", FAKE % ("joined", "2", "Bot B", "2", "joined"))
    time.sleep(3)
    lua("A", "coop8_lobby_set_ready(true) return 1")
    sp.gui_call("B", "app.GUIMainMenu", "onNewGame")
    time.sleep(3)
    lua("B", f"sdk.get_managed_singleton('app.GameRecordManager'):call('setDifficulty', {CASUAL}, false) return 1")
    sp.gui_call("B", "app.GUIMainMenu", "onDecideDifficulty")
    time.sleep(1)
    lua("B", UNSTICK)
    t0, last = time.time(), None
    while time.time() - t0 < int(sys.argv[1] if len(sys.argv) > 1 else 300):
        r = {c: lua(c, SEE)[:230] for c in "AB"}
        if r != last:
            print("%3d" % (time.time() - t0), *("%s: %s" % x for x in r.items()), sep="\n    ", flush=True)
        last = r
        time.sleep(5)
    for c in "AB":
        lua(c, "coop8_session_fake = nil return 1")
    check("saves unchanged", saves() == before)
    done("OPENING")


if __name__ == "__main__":
    main()
