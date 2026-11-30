"""winshot.py (dev only, read-only): screenshot one bot copy's window to a PNG, standard library only.

    python -I winshot.py A|B out.png [scale]      scale 0.5 = half size (default 0.5)

PrintWindow with PW_RENDERFULLCONTENT (works for DX12 windows through DWM, even when covered; not minimized).
No input is sent and the window is not brought to the front.
"""
import ctypes
import ctypes.wintypes as wt
import os
import struct
import sys
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import start_pair as sp  # noqa: E402

user32, gdi32 = ctypes.windll.user32, ctypes.windll.gdi32
user32.SetProcessDPIAware()


class BITMAPINFOHEADER(ctypes.Structure):
    _fields_ = [("biSize", wt.DWORD), ("biWidth", wt.LONG), ("biHeight", wt.LONG), ("biPlanes", wt.WORD),
                ("biBitCount", wt.WORD), ("biCompression", wt.DWORD), ("biSizeImage", wt.DWORD),
                ("biXPelsPerMeter", wt.LONG), ("biYPelsPerMeter", wt.LONG), ("biClrUsed", wt.DWORD),
                ("biClrImportant", wt.DWORD)]


def grab(hwnd):
    r = wt.RECT()
    user32.GetClientRect(hwnd, ctypes.byref(r))
    w, h = r.right, r.bottom
    hdc = user32.GetDC(hwnd)
    mem = gdi32.CreateCompatibleDC(hdc)
    bmp = gdi32.CreateCompatibleBitmap(hdc, w, h)
    gdi32.SelectObject(mem, bmp)
    user32.PrintWindow(hwnd, mem, 1 | 2)          # PW_CLIENTONLY | PW_RENDERFULLCONTENT
    bi = BITMAPINFOHEADER(ctypes.sizeof(BITMAPINFOHEADER), w, -h, 1, 32, 0, 0, 0, 0, 0, 0)
    buf = ctypes.create_string_buffer(w * h * 4)
    gdi32.GetDIBits(mem, bmp, 0, h, buf, ctypes.byref(bi), 0)
    gdi32.DeleteObject(bmp)
    gdi32.DeleteDC(mem)
    user32.ReleaseDC(hwnd, hdc)
    return w, h, buf.raw


def write_png(path, w, h, bgra, scale):
    step = max(1, int(round(1 / scale)))
    ow, oh = (w + step - 1) // step, (h + step - 1) // step
    rows = []
    for y in range(0, h, step):
        row = bgra[y * w * 4:(y + 1) * w * 4]
        px = bytearray()
        for x in range(0, w, step):
            b, g, r = row[x * 4], row[x * 4 + 1], row[x * 4 + 2]
            px += bytes((r, g, b))
        rows.append(b"\x00" + bytes(px))
    raw = zlib.compress(b"".join(rows), 6)

    def chunk(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", ow, oh, 8, 2, 0, 0, 0))
                + chunk(b"IDAT", raw) + chunk(b"IEND", b""))
    return ow, oh


def light(c, step=8):
    """(brightest, share of points brighter than 60) over every step-th pixel of copy c's window, 0..255 / 0..1;
    None when it has no window. A black frame (the screen never faded in) reads (15, 0.0) (2026-11-29)."""
    pid = sp.copy_pids().get(c)
    hwnd = pid and sp.window_of(pid)
    if not hwnd:
        return None
    w, h, data = grab(hwnd)
    top, lit, n = 0, 0, 0
    for y in range(0, h, step):
        base = y * w * 4
        for x in range(0, w, step):
            i = base + x * 4
            v = (data[i + 2] * 299 + data[i + 1] * 587 + data[i] * 114) // 1000
            top = max(top, v)
            lit += v > 60
            n += 1
    return top, (lit / n if n else 0.0)


def main(argv):
    c, out = argv[1], argv[2]
    scale = float(argv[3]) if len(argv) > 3 else 0.5
    pid = sp.copy_pids().get(c)
    hwnd = pid and sp.window_of(pid)
    if not hwnd:
        print(f"copy {c}: no window")
        return 1
    w, h, data = grab(hwnd)
    ow, oh = write_png(out, w, h, data, scale)
    print(f"{out}: {ow}x{oh} (window {w}x{h})")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
