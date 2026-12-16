"""t_hostworld_menu_lib.py (dev only): to the main menu, and joining from it with a made-up session (no Steam call)."""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hwlib import *  # noqa: F401,F403
TPS = "tps" in sys.argv[1:]
FAKE = ('coop8_session_fake = { state = "%s", type = "public", lobby = "109775241000000001", owner = "2", '
        'owner_name = "Bot B", peer = "2", peer_name = "Bot B", members = 2, error = "-" } return 1')


def to_menu(c):
    lua(c, "local stm = sdk.get_managed_singleton('app.SceneTransitionManager') return tostring(pcall(stm.call, stm, 'requestMainMenuJump', false))")
    sp.wait_gui(c, "GUITitle", 120)
    for _ in range(6):
        sp.gui_call(c, "app.GUITitle", "onMainMenu")
        if sp.wait_gui(c, "GUIMainMenu", 15):
            time.sleep(4)
            return True
    return False


def join(setting):
    lua("A", FAKE % "none")
    time.sleep(1.5)
    lua("A", "coop8_join_world = '%s' sdk.get_managed_singleton('app.GameRecordManager'):call('setTPSMode', %s) "
             "coop8_lobby_note_join('109775241000000001', 'Chapter 2-1') return 1" % (setting, "true" if TPS else "false"))
    lua("A", FAKE % "joined")
