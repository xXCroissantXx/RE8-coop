"""title_only.py (dev only): start ONE test copy and stop at the game's main menu (no keys sent).

    python -I title_only.py B
"""
import os, subprocess, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import start_pair as sp


def main(c):
    if c in sp.copy_pids():
        sp.log(f"{c}: already running")
    else:
        sp.prepare(only=c)
        d = sp.COPIES[c]["dir"]
        subprocess.Popen([os.path.join(d, "re8.exe")], cwd=d, close_fds=True, creationflags=0x00000008 | 0x00000200)
    if not sp.wait_gui(c, "GUITitle", 300):
        sp.log(f"{c}: no title screen"); return 1
    subprocess.run(["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", os.path.join(HERE, "mute_bots.ps1"), "-Only", c],
                   capture_output=True, text=True)
    sp.log(f"{c}: title screen")
    for _ in range(6):
        sp.gui_call(c, "app.GUITitle", "onMainMenu")
        if sp.wait_gui(c, "GUIMainMenu", 15):
            sp.log(f"{c}: main menu"); return 0
    return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1] if len(sys.argv) > 1 else "B"))
