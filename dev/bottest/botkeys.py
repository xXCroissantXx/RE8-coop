"""botkeys.py (dev only): send keys or a mouse click to ONE bot copy's window, with start_pair's safety rules.

    python -I botkeys.py B enter                 keys: up down enter esc back f   (several: "down down enter")
    python -I botkeys.py B click 0.5 0.62        left click at a point of the client area (fractions of w, h)

Waits until the owner has been idle IDLE_NEEDED s, brings that copy's window to the front, checks it really is in
front right before sending, sends, then gives the front back to the window that had it and puts the mouse back.
Only bot copies (by PID from their folders); never the owner's game.
"""
import ctypes
import ctypes.wintypes as wt
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import start_pair as sp  # noqa: E402

user32 = ctypes.windll.user32
KEYS = {"up": (0x48, True), "down": (0x50, True), "enter": (0x1C, False), "esc": (0x01, False),
        "back": (0x0E, False), "f": (0x21, False), "left": (0x4B, True), "right": (0x4D, True)}


def send(c, action, args, deadline=None):
    deadline = deadline or time.time() + 3 * 3600
    pid = sp.copy_pids().get(c)
    if not pid:
        print(f"copy {c} not running"); return False
    while time.time() < deadline:
        if sp.idle_seconds() < sp.IDLE_NEEDED:
            time.sleep(5); continue
        hwnd = sp.window_of(pid)
        prev = user32.GetForegroundWindow()
        pt = wt.POINT(); user32.GetCursorPos(ctypes.byref(pt))
        try:
            if not sp.bring_to_front(hwnd):
                time.sleep(5); continue
            if user32.GetForegroundWindow() != hwnd:
                continue
            if action == "click":
                r = wt.RECT(); user32.GetClientRect(hwnd, ctypes.byref(r))
                p = wt.POINT(int(r.right * float(args[0])), int(r.bottom * float(args[1])))
                user32.ClientToScreen(hwnd, ctypes.byref(p))
                user32.SetCursorPos(p.x, p.y); time.sleep(0.4)          # hover first (the list follows the mouse)
                user32.mouse_event(0x0002, 0, 0, 0, 0); time.sleep(0.08)  # left down
                user32.mouse_event(0x0004, 0, 0, 0, 0); time.sleep(0.5)   # left up
            else:
                r = wt.RECT(); user32.GetWindowRect(hwnd, ctypes.byref(r))
                user32.SetCursorPos(r.left + 120, r.top + 12)  # pointer off the list (it follows the mouse)
                time.sleep(0.2)
                for k in [action] + list(args):
                    sc, ext = KEYS[k]
                    sp.tap(sc, ext)
            print(f"copy {c}: sent {action} {' '.join(args)}")
            return True
        finally:
            user32.SetCursorPos(pt.x, pt.y)
            if prev and prev != hwnd:
                sp.bring_to_front(prev)
    return False


if __name__ == "__main__":
    sys.exit(0 if send(sys.argv[1], sys.argv[2], sys.argv[3:]) else 1)
