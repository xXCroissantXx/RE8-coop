"""rejoin.py (dev only): restart ONE test copy (A or B) and get it back into the game; the other keeps running.

    python -I rejoin.py A          (copy A = C:\\RE8-coop-test2)
    python -I rejoin.py B          (copy B = C:\\RE8-coop-test; also loads the bot's helpers)

For a copy that got stuck (a locked pause menu in a background window, 2026-11-28). Stops only that copy's
re8.exe (by its folder), copies the current scripts in (start_pair.prepare), starts it detached, and goes through
the title / Continue / "Load most recent saved data?" / "F to continue" screens with start_pair's own steps
(the keys wait for the owner to be idle 60 s and go only to that copy's window).
"""
import os, subprocess, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import start_pair as sp


MODE_LUA = """local tps = %s
local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
local grm = sdk.get_managed_singleton("app.GameRecordManager")
if stm then pcall(stm.call, stm, "set_isBootTPSModeFlg", tps) end
if grm then pcall(grm.call, grm, "setTPSMode", tps) end
return "boot flag=" .. tostring(stm and stm:call("get_isBootTPSModeFlg")) .. " record=" .. tostring(grm and grm:call("isTPSMode"))"""


def set_mode(c, mode):
    if mode:
        sp.log(f"{c}: {mode}: {sp.lua(c, MODE_LUA % ('true' if mode == 'tps' else 'false'))}")


def main(c, mode=None):
    if c not in sp.COPIES:
        print("copy A or B"); return 2
    pid = sp.copy_pids().get(c)
    if pid:
        subprocess.run(["taskkill", "/PID", str(pid), "/F"], capture_output=True)
        for _ in range(30):
            if c not in sp.copy_pids():
                break
            time.sleep(1)
    sp.prepare(only=c)                 # current scripts, link config, saving blocked (this copy only)
    d = sp.COPIES[c]["dir"]
    subprocess.Popen([os.path.join(d, "re8.exe")], cwd=d, close_fds=True, creationflags=0x00000008 | 0x00000200)
    for _ in range(60):
        pid = sp.copy_pids().get(c)
        if pid:
            break
        time.sleep(2)
    if not pid:
        sp.log(f"{c}: didn't start"); return 1
    if not sp.wait_gui(c, "GUITitle", 300):
        sp.log(f"{c}: no title screen"); return 1
    subprocess.run(["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", os.path.join(HERE, "mute_bots.ps1"), "-Only", c],
                   capture_output=True, text=True)
    set_mode(c, mode)
    for _ in range(6):
        sp.gui_call(c, "app.GUITitle", "onMainMenu")
        if sp.wait_gui(c, "GUIMainMenu", 15):
            break
    set_mode(c, mode)
    for _ in range(6):
        sp.gui_call(c, "app.GUIMainMenu", "onContinue")
        if sp.wait_gui(c, "GUIDialog", 12):
            break
    if not sp.answer_yes(c, pid, time.time() + 3 * 3600):
        sp.log(f"{c}: couldn't answer the dialog"); return 1
    ok = sp.press_continue(c, pid, time.time() + 3 * 3600)
    sp.log(f"{c}: {'IN THE GAME' if ok else 'NOT in the game'}")
    if ok:
        files = ["bot_prelude.lua"] + ([os.path.join("snip", f) for f in ("bot_walk.lua", "bot_ladder.lua", "bot_fight.lua")] if c == "B" else [])
        for f in files:
            sp.log(f"{c}: {f}: {sp.v8bots.lua(c, open(os.path.join(HERE, f), encoding='utf-8').read(), 30)}")
        sp.log(f"{c}: {sp.v8bots.lua(c, 'return B.god_on()')}")
    return 0 if ok else 1


if __name__ == "__main__":
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    mode = "fps" if "--fps" in sys.argv else "tps" if "--tps" in sys.argv else None
    sys.exit(main(args[0] if args else "B", mode))
