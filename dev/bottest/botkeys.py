"""botkeys.py (dev only): send keys or a mouse click to ONE bot copy's window, with start_pair's safety rules.

    python -I botkeys.py B enter                 keys: up down enter esc back f   (several: "down down enter")
    python -I botkeys.py B click 0.5 0.62        left click at a point of the client area (fractions of w, h)
    python -I botkeys.py B rclick 0.5 0.62       right click there (the game's mouse Back on its sub-screens)
    python -I botkeys.py B hover 0.5 0.62        only move the mouse there (the selection follows it), no click
    python -I botkeys.py B seq click:0.5:0.83 wait:1.5 esc wait:1.5 clickhere
                                                 steps in one go (one idle check, the window kept in front): click /
                                                 rclick / hover:x:y, clickhere (no move), wait:s, a key (pointer stays),
                                                 hold:w:3 (a key held 3 s: w a s d shift; several: hold:w+shift:3),
                                                 aimhold:w:3 (aiming too)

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
        "back": (0x0E, False), "f": (0x21, False), "left": (0x4B, True), "right": (0x4D, True),
        "tab": (0x0F, False),     # Tab: the game's inventory
        "m": (0x32, False),       # M: the game's map (2026-11-30, the friend on the map)
        "w": (0x11, False), "a": (0x1E, False), "s": (0x1F, False), "d": (0x20, False),   # walking (2026-12-01)
        "shift": (0x2A, False),
        "f9": (0x43, False),      # F9: the mod's drawn co-op menu (2026-12-05, t_f9_pause.py)
        "insert": (0x52, True),   # Insert: REFramework's own menu (2026-12-20, its Dump SDK button)
        "r": (0x13, False), "1": (0x02, False), "2": (0x03, False), "3": (0x04, False)}   # reload, weapon slots


def usable(hwnd):
    """The window is restored, in front, and has a real client area: a minimized one (2026-11-29: client 0x0 at
    -32000) would turn a point of it into the screen's corner, outside the copy."""
    r = wt.RECT(); user32.GetClientRect(hwnd, ctypes.byref(r))
    return (not user32.IsIconic(hwnd)) and r.right >= 200 and r.bottom >= 150 and user32.GetForegroundWindow() == hwnd


def pointer_over(hwnd):
    """The pointer is over that very window: a click where it is goes there, not into another program (2026-12-24: the truck test's
    clicks went into the owner's browser)."""
    user32.WindowFromPoint.argtypes, user32.WindowFromPoint.restype = [wt.POINT], wt.HWND
    user32.GetAncestor.argtypes, user32.GetAncestor.restype = [wt.HWND, wt.UINT], wt.HWND
    p = wt.POINT(); user32.GetCursorPos(ctypes.byref(p))
    at = user32.WindowFromPoint(p)
    return bool(at) and user32.GetAncestor(at, 2) == hwnd


def spot(w, h, fx, fy):
    """where in a window of w x h: fx, fy are fractions of the game's 16:9 picture, which has black bars in a window of another shape
    (2026-12-22: the copies' windows were 640x480, and every click landed about a line too low)"""
    pw, ph = min(w, h * 16 / 9), min(h, w * 9 / 16)
    return int((w - pw) / 2 + pw * fx), int((h - ph) / 2 + ph * fy)


def pointer(hwnd, action, fx, fy):
    """Move the pointer to (fx, fy) of the client area with real moves, then click / right click / only hover."""
    if not usable(hwnd):
        raise RuntimeError("the copy's window is minimized or not in front: nothing sent")
    r = wt.RECT(); user32.GetClientRect(hwnd, ctypes.byref(r))
    p = wt.POINT(*spot(r.right, r.bottom, fx, fy))
    user32.ClientToScreen(hwnd, ctypes.byref(p))
    user32.SetCursorPos(p.x, p.y); time.sleep(0.1)          # hover first (the list follows the mouse)
    # small real moves too: a jump of the pointer alone doesn't wake the game's mouse (on controller prompts it ignored
    # the hover, and a click then took the line under the controller's cursor)
    for dx in (3, -3, 3, -3):
        user32.mouse_event(0x0001, dx, 0, 0, 0); time.sleep(0.05)
    time.sleep(0.3)
    if action == "hover":
        time.sleep(0.4)
        return
    down, up = (0x0002, 0x0004) if action == "click" else (0x0008, 0x0010)    # left / right button
    user32.mouse_event(down, 0, 0, 0, 0); time.sleep(0.08)
    user32.mouse_event(up, 0, 0, 0, 0); time.sleep(0.5)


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
            if not usable(hwnd):                                    # restored, in front, a real client area
                time.sleep(2); continue
            if action == "seq":
                for step in args:
                    if not usable(hwnd):                              # the owner took the front, or it was minimized
                        print(f"copy {c}: stopped before {step} (another window in front, or minimized)"); return False
                    k, *a = step.split(":")
                    if k in ("click", "rclick", "hover"):
                        pointer(hwnd, k, float(a[0]), float(a[1]))
                    elif k == "drag":                                # drag:x0:y0:x1:y1, left button held (a menu's
                        if not usable(hwnd):                         # resize grip; 2026-12-20, REFramework's menu)
                            raise RuntimeError("the copy's window is minimized or not in front: nothing sent")
                        r = wt.RECT(); user32.GetClientRect(hwnd, ctypes.byref(r))
                        f = [float(x) for x in a]
                        p0 = wt.POINT(int(r.right * f[0]), int(r.bottom * f[1])); user32.ClientToScreen(hwnd, ctypes.byref(p0))
                        p1 = wt.POINT(int(r.right * f[2]), int(r.bottom * f[3])); user32.ClientToScreen(hwnd, ctypes.byref(p1))
                        user32.SetCursorPos(p0.x, p0.y); time.sleep(0.3)
                        user32.mouse_event(0x0002, 0, 0, 0, 0); time.sleep(0.2)
                        for i in range(1, 21):
                            user32.SetCursorPos(p0.x + (p1.x - p0.x) * i // 20, p0.y + (p1.y - p0.y) * i // 20); time.sleep(0.03)
                        time.sleep(0.2); user32.mouse_event(0x0004, 0, 0, 0, 0); time.sleep(0.5)
                    elif k == "chord":                               # chord:shift+tab: the first keys held, the last
                        ks = [KEYS[n] for n in a[0].split("+")]      # tapped, then let go (2026-12-20: Shift+Tab =
                        for sc, ext in ks[:-1]:                      # Steam's overlay while sprinting)
                            user32.keybd_event(0, sc, 8 | (1 if ext else 0), 0); time.sleep(0.15)
                        if len(a) > 1:                               # chord:w+shift+tab:1.5 - held 1.5 s first
                            time.sleep(float(a[1]))
                        try:
                            sp.tap(*ks[-1])
                        finally:
                            for sc, ext in reversed(ks[:-1]):
                                user32.keybd_event(0, sc, 8 | (1 if ext else 0) | 2, 0)
                        time.sleep(0.3)
                    elif k in ("clickhere", "dclickhere") and not pointer_over(hwnd):
                        print(f"copy {c}: stopped before {step} (the pointer isn't over its window)"); return False
                    elif k == "clickhere":                           # a click where the pointer already is
                        user32.mouse_event(0x0002, 0, 0, 0, 0); time.sleep(0.08)
                        user32.mouse_event(0x0004, 0, 0, 0, 0); time.sleep(0.5)
                    elif k == "dclickhere":                          # a double click there (0.12 s between clicks)
                        for _ in range(2):
                            user32.mouse_event(0x0002, 0, 0, 0, 0); time.sleep(0.04)
                            user32.mouse_event(0x0004, 0, 0, 0, 0); time.sleep(0.08)
                        time.sleep(0.5)
                    elif k == "wait":
                        time.sleep(float(a[0]))
                    elif k in ("hold", "aimhold"):                   # hold:<key>[+<key>]:<s> (aimhold: the right
                        held = [KEYS[n] for n in a[0].split("+")]    # mouse button held too, the game's aim), let go
                        if k == "aimhold":                           # at once if the front is lost (the pointer isn't
                            user32.mouse_event(0x0008, 0, 0, 0, 0); time.sleep(0.4)     # moved: that turns the camera)
                        for sc, ext in held:                         # KEYEVENTF_SCANCODE (| EXTENDEDKEY)
                            user32.keybd_event(0, sc, 8 | (1 if ext else 0), 0)
                        try:
                            end = time.time() + float(a[1])
                            while time.time() < end:
                                if not usable(hwnd):
                                    print(f"copy {c}: let go of {a[0]} early (another window in front)"); break
                                time.sleep(0.05)
                        finally:
                            for sc, ext in reversed(held):
                                user32.keybd_event(0, sc, 8 | (1 if ext else 0) | 2, 0)  # KEYEVENTF_KEYUP
                            if k == "aimhold":
                                user32.mouse_event(0x0010, 0, 0, 0, 0)                 # right button up
                            time.sleep(0.3)
                    else:                                           # a key, the pointer stays where it is
                        sc, ext = KEYS[k]
                        sp.tap(sc, ext)
            elif action in ("click", "rclick", "hover"):
                pointer(hwnd, action, float(args[0]), float(args[1]))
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
