"""tps_continue.py (dev only): put a RUNNING bot copy in THIRD person with no keys, then (optionally) load a save slot.

    python -I tps_continue.py A            (third person, the latest save)
    python -I tps_continue.py A 3          (third person, then save slot 3, loaded from inside the game)
    VIEW=fps python -I tps_continue.py B 3 (the same way back to FIRST person: load_slot.py's "fps" leaves a game
                                            that is in third person there, bot B 2026-12-05)

Found 2026-11-29: StartLoadAuto from the main menu ignores the third-person flags (load_nokeys.lua with LOAD_TPS came
in first person: the boot flag was reset). The main menu's own Continue reads them: set
SceneTransitionManager.set_isBootTPSModeFlg(true) + GameRecordManager.setTPSMode(true), call GUIMainMenu.onContinue
and onContinueDecide (the "Load most recent saved data?" Yes), answer "F to continue" (snip/nk_confirm.lua), close the
dialog it leaves drawn. A slot loaded from inside a third-person game stays in third person (load_nokeys.lua,
LOAD_TPS = true; since 2026-11-30 with the jump's argument false, as the menu's own Continue passes it: true had left
bot A on a black screen). No key is sent at any point.
"""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import start_pair as sp  # noqa: E402
from rejoin import MODE_LUA  # noqa: E402

IS_TPS = "return tostring(sdk.find_type_definition('app.UtilApp'):get_method('isTPSGameMode'):call(nil))"
CLOSE_DIALOG = """local sc = sdk.call_native_func(sdk.get_native_singleton('via.SceneManager'), sdk.find_type_definition('via.SceneManager'), 'get_CurrentScene')
local n = 0
for _, d in ipairs(sc:call('findComponents(System.Type)', sdk.typeof('app.GUIDialog')):get_elements()) do
    local go = d:call('get_GameObject')
    if go and go:call('get_DrawSelf') then pcall(d.call, d, 'closeDialog', nil) n = n + 1 end
end
return 'dialogs closed: ' .. n"""


def main(c, slot=None):
    sp.v8bots.lua(c, "local stm = sdk.get_managed_singleton('app.SceneTransitionManager') return tostring(pcall(stm.call, stm, 'requestMainMenuJump', false))")
    if not sp.wait_gui(c, "GUITitle", 120) and not sp.wait_gui(c, "GUIMainMenu", 5):
        sp.log(f"{c}: no title / menu"); return 1
    for _ in range(6):
        sp.gui_call(c, "app.GUITitle", "onMainMenu")
        if sp.wait_gui(c, "GUIMainMenu", 15):
            break
    tps = 'false' if os.environ.get('VIEW') == 'fps' else 'true'
    sp.log(f"{c}: {sp.lua(c, MODE_LUA % tps)}")
    for _ in range(6):
        sp.gui_call(c, "app.GUIMainMenu", "onContinue")
        if sp.wait_gui(c, "GUIDialog", 12):
            break
    sp.gui_call(c, "app.GUIMainMenu", "onContinueDecide")
    sp.log(f"{c}: {sp.v8bots.lua(c, open(os.path.join(HERE, 'snip', 'nk_confirm.lua'), encoding='utf-8').read(), 20)}")
    end = time.time() + 240
    while time.time() < end:
        time.sleep(3)
        ok, w = sp.in_game(c)
        if ok and not sp.transition_running(c):
            break
    sp.log(f"{c}: {sp.v8bots.lua(c, CLOSE_DIALOG, 10)}")
    sp.log(f"{c}: third person = {sp.v8bots.lua(c, IS_TPS, 10)}; {sp.where(c)}")
    if slot is not None:
        sp.v8bots.lua(c, f"LOAD_TPS = {tps} LOAD_SLOT = {int(slot)} return 1")
        sp.v8bots.lua(c, open(os.path.join(HERE, "snip", "load_nokeys.lua"), encoding="utf-8").read(), 20)
        path = os.path.join(sp.v8bots.COPIES[c], "reframework", "data", "coop8_load.txt")
        end = time.time() + 240
        t = ""
        while time.time() < end:
            t = open(path, encoding="utf-8", errors="replace").read()
            if "phase=done" in t:
                break
            time.sleep(2)
        sp.log(f"{c}: " + t.strip().replace("\n", " | "))
    time.sleep(3)
    for f in ["bot_prelude.lua", "snip/keep_unpaused.lua", "snip/_press.lua"]:
        sp.v8bots.lua(c, open(os.path.join(HERE, f), encoding="utf-8").read(), 30)
    sp.log(f"{c}: {sp.v8bots.lua(c, 'return B.god_on() .. \" \" .. B.state()')}")
    return 0


if __name__ == "__main__":
    a = sys.argv[1:]
    sys.exit(main(a[0], a[1] if len(a) > 1 else None))
