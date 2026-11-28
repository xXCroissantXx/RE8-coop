"""bot_join.py (dev only): the owner plays copy A themself; this starts bot copy B and gets it into the game.
B's sound is muted, A's is left alone. The "Load most recent saved data?" box needs real keys (Up, Enter) sent to
B's window, which waits until the owner has been idle IDLE_NEEDED s (start_pair.answer_yes)."""
import os, subprocess, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import start_pair as sp


def mute_b():
    r = subprocess.run(["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", os.path.join(HERE, "mute_bots.ps1"), "-Only", "B"],
                       capture_output=True, text=True)
    sp.log((r.stdout or r.stderr).strip())


def main():
    pids = sp.copy_pids()
    if "B" not in pids:
        exe, cwd = os.path.join(sp.COPIES["B"]["dir"], "re8.exe"), sp.COPIES["B"]["dir"]
        subprocess.Popen([exe], cwd=cwd, close_fds=True, creationflags=0x00000008 | 0x00000200)
        for _ in range(60):
            pids = sp.copy_pids()
            if "B" in pids:
                break
            time.sleep(2)
    sp.log(f"copies: {pids}")
    if "B" not in pids:
        return 1
    c = "B"
    if not sp.wait_gui(c, "GUITitle", 300):
        sp.log("B: no title screen"); return 1
    mute_b()
    for attempt in range(6):
        sp.gui_call(c, "app.GUITitle", "onMainMenu")
        if sp.wait_gui(c, "GUIMainMenu", 15):
            break
    else:
        sp.log("B: main menu didn't open"); return 1
    for attempt in range(6):
        sp.gui_call(c, "app.GUIMainMenu", "onContinue")
        if sp.wait_gui(c, "GUIDialog", 12):
            break
    else:
        sp.log("B: Continue dialog didn't open"); return 1
    sp.log("B: WAITING FOR OWNER IDLE (dialog open)")
    if not sp.answer_yes(c, pids[c], time.time() + 3 * 3600):
        sp.log("B: couldn't answer the dialog"); return 1
    ok = sp.press_continue(c, pids[c], time.time() + 3 * 3600)
    sp.log(f"B: {'IN THE GAME' if ok else 'NOT in the game'}: {sp.where(c).strip()}")
    mute_b()
    if ok:
        # the bot's brains: god mode, and walking after the owner
        for f in ("bot_prelude.lua", os.path.join("snip", "bot_walk.lua"), os.path.join("snip", "bot_ladder.lua"), os.path.join("snip", "bot_fight.lua")):
            r = sp.v8bots.lua("B", open(os.path.join(HERE, f), encoding="utf-8").read(), 30)
            sp.log(f"B: {f}: {r}")
        sp.log(f"B: {sp.v8bots.lua('B', 'return B.god_on()')}")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
