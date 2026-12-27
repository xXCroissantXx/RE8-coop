"""winplace.py (dev): puts a test copy's window somewhere without a frame, not in front (as a split-screen half).
    python -I winplace.py B x y w h"""
import ctypes, ctypes.wintypes as wt, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import start_pair as sp  # noqa: E402
u = ctypes.windll.user32
u.SetProcessDPIAware()
u.GetWindowLongPtrW.restype = ctypes.c_ssize_t
u.GetWindowLongPtrW.argtypes = [wt.HWND, ctypes.c_int]
u.SetWindowLongPtrW.argtypes = [wt.HWND, ctypes.c_int, ctypes.c_ssize_t]


def window(pid):
    best = [0, None]

    @ctypes.WINFUNCTYPE(wt.BOOL, wt.HWND, wt.LPARAM)
    def cb(h, _):
        p, r = wt.DWORD(), wt.RECT()
        u.GetWindowThreadProcessId(h, ctypes.byref(p))
        if p.value == pid and u.IsWindowVisible(h):
            u.GetWindowRect(h, ctypes.byref(r))
            a = (r.right - r.left) * (r.bottom - r.top)
            if a > best[0]:
                best[:] = [a, h]
        return True
    u.EnumWindows(cb, 0)
    return best[1]


def place(c, x, y, w, h):
    win = window(sp.copy_pids()[c])
    st = u.GetWindowLongPtrW(win, -16)
    u.SetWindowLongPtrW(win, -16, st & ~(0xC00000 | 0x40000 | 0x80000 | 0x20000 | 0x10000))
    u.SetWindowPos(win, None, x, y, w, h, 0x4000 | 0x10 | 0x4 | 0x200 | 0x20)


if __name__ == "__main__":
    place(sys.argv[1], *map(int, sys.argv[2:6]))
