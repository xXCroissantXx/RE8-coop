"""load_slot.py (dev only): send a RUNNING bot copy back to the main menu and load a save slot, with no keys.

    python -I load_slot.py B 1        (slot 1; "latest" for the latest save)
    python -I load_slot.py B latest tps    (third person; "fps" first person; none: LOAD_TPS nil)
"""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import start_pair as sp  # noqa: E402


def main(c, slot, view=None):
    sp.v8bots.lua(c, "local stm = sdk.get_managed_singleton('app.SceneTransitionManager') return tostring(pcall(stm.call, stm, 'requestMainMenuJump', false))")
    if not sp.wait_gui(c, "GUITitle", 120) and not sp.wait_gui(c, "GUIMainMenu", 5):
        sp.log(f"{c}: no title / menu"); return 1
    for _ in range(6):
        sp.gui_call(c, "app.GUITitle", "onMainMenu")
        if sp.wait_gui(c, "GUIMainMenu", 15):
            break
    slot_lua = "nil" if slot == "latest" else str(int(slot))
    tps_lua = {"tps": "true", "fps": "false"}.get(view, "nil")
    sp.v8bots.lua(c, f"LOAD_TPS = {tps_lua} LOAD_SLOT = {slot_lua} return 1")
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
    for f in ["bot_prelude.lua", "snip/keep_unpaused.lua", "snip/_press.lua"] + (["snip/bot_walk.lua", "snip/bot_ladder.lua", "snip/bot_fight.lua"] if c == "B" else []):
        sp.v8bots.lua(c, open(os.path.join(HERE, f), encoding="utf-8").read(), 30)
    sp.log(f"{c}: {sp.v8bots.lua(c, 'BOT_WALK = BOT_WALK or {} BOT_WALK.on = false BOT_WALK.follow2 = false return B.god_on() .. \" \" .. B.state()')}")
    return 0 if "in the game" in t else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else "latest", sys.argv[3] if len(sys.argv) > 3 else None))
