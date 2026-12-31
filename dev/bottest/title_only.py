"""title_only.py (dev only): start ONE test copy and stop at the game's main menu (no keys sent).

    python -I title_only.py B
"""
import os, subprocess, sys, threading, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import start_pair as sp


def mute(c, again=0):
    """Mutes that copy (Windows volume mixer); again: s to keep trying until its sound is there to be muted (owner
    2026-12-23: the fourth copy silent from its first start; the intro plays before the title screen)."""
    end = time.time() + again
    while True:
        r = subprocess.run(["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", os.path.join(HERE, "mute_bots.ps1"), "-Only", {"A": "C", "B": "D"}[c] if sp.v8bots.PAIR2 else c],
                           capture_output=True, text=True).stdout
        if "muted: " in r and "muted: 0 " not in r:
            sp.log(f"{c}: muted"); return True
        if time.time() >= end:
            return False
        time.sleep(0.5)


def main(c):
    if c in sp.copy_pids():
        sp.log(f"{c}: already running")
    else:
        os.environ.get("COOP8_PACK") or sp.prepare(only=c)      # (split_pack.py: the package's own files)
        d = sp.COPIES[c]["dir"]
        subprocess.Popen([os.path.join(d, "re8.exe")], cwd=d, close_fds=True, creationflags=0x00000008 | 0x00000200)
        threading.Thread(target=mute, args=(c, 90), daemon=True).start()
    # (a system save from a game with more of the expansions than this copy has: "... data could not be found", with OK, before the title)
    end, seen = time.time() + 300, False
    while not seen:
        if time.time() > end:
            sp.log(f"{c}: no title screen"); return 1
        shown = sp.gui_list(c)
        seen = "GUITitle" in shown
        if not seen and "app.GUIDialog@" in shown:
            import mercslib as ml
            if ml.lua(c, ml.OK_DIALOG) == "box":
                sp.log(f"{c}: the game's message at the start: OK"); ml.press(c, "GUIDialog")
        seen or time.sleep(2)
    mute(c)
    sp.log(f"{c}: title screen")
    for _ in range(6):
        sp.gui_call(c, "app.GUITitle", "onMainMenu")
        if sp.wait_gui(c, "GUIMainMenu", 15):
            if os.environ.get("COOP8_FOUR") or sp.v8bots.PAIR2:             # (four games fill a 16 GB graphics card otherwise)
                import v8bots
                sp.log(f"{c}: {v8bots.lua(c, open(os.path.join(HERE, 'snip', '_lowtex.lua'), encoding='utf-8').read(), 15)}")
            sp.log(f"{c}: main menu"); return 0
    return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1] if len(sys.argv) > 1 else "B"))
