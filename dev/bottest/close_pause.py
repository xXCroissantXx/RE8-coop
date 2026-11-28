"""close_pause.py (dev only): close a copy's open pause menu (or a story-opened map / sub menu) with Escape.

    python -I close_pause.py B

Same safety as start_pair's keys: waits until the owner has been idle IDLE_NEEDED s, brings that copy's window to
the front, checks it really is in front right before the key, presses Escape once, then puts the window that was
in front back. Does nothing if the copy's pause menu isn't drawn.
"""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import start_pair as sp

SC_ESC = 0x01
# the pause menu, or a menu a story event opened (2026-11-28: the barn's end scene opens the map with
# GUISubMenu.openEventSubMenu and waits for the player to close it; the bot copy sat on it for minutes)
MENU_DRAWN = ('local function d(t) local m=B.find_all(t)[1] return m ~= nil and m:call("get_GameObject"):call("get_DrawSelf") == true end '
              'return tostring(d("app.GUIPauseMenu") or d("app.GUISubMenu"))')


def menu_open(c):
    ok, t = sp.v8bots.lua(c, MENU_DRAWN, 10)
    return ok and t.strip() == "true"


def main(c):
    if not menu_open(c):
        print(f"copy {c}: no pause menu open"); return 0
    pid = sp.copy_pids().get(c)
    hwnd = pid and sp.window_of(pid)
    if not hwnd:
        print(f"copy {c}: window not found"); return 1
    deadline = time.time() + 3600
    while time.time() < deadline:
        if sp.idle_seconds() < sp.IDLE_NEEDED:
            time.sleep(5); continue
        prev = sp.user32.GetForegroundWindow()
        try:
            if not sp.bring_to_front(hwnd):
                time.sleep(5); continue
            if sp.user32.GetForegroundWindow() == hwnd and sp.idle_seconds() >= sp.IDLE_NEEDED - 2:
                sp.tap(SC_ESC)
        finally:
            if prev:
                sp.user32.SetForegroundWindow(prev)
        time.sleep(1.5)
        if not menu_open(c):
            print(f"copy {c}: pause menu closed"); return 0
    print(f"copy {c}: pause menu still open"); return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1] if len(sys.argv) > 1 else "B"))
