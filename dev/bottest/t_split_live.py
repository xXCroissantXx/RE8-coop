"""t_split_live.py (dev): player 1's game goes to half the screen and back (coop8_split_begin / _end), as it runs. Copy A, already up.
    python -I -X utf8 t_split_live.py window|borderless|full [play] [kill]
full: only while nobody is at the PC (it takes the whole screen). kill: the game is ended half size, twice, and started again."""
import ctypes, os, subprocess, sys, time
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import start_pair as sp, v8bots, winplace  # noqa: E402
C, KIND, ARGS = "A", sys.argv[1], sys.argv[2:]
MODE = {"window": 0, "full": 1, "borderless": 2}[KIND]
bad = []
PRE = """local r = sdk.get_native_singleton("via.render.Renderer") local rt = sdk.find_type_definition("via.render.Renderer")
local function g(n, ...) return sdk.call_native_func(r, rt, n, ...) end """
LOOK = "local t, o = coop8_split.io.reading(), {} for k, v in pairs(t) do o[#o + 1] = k .. '=' .. tostring(v) end table.sort(o) return table.concat(o, ' ')"
MORE = """local v = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_MainView")
local w, m = v:call("get_WindowSize"), v:call("get_PrimaryCamera"):call("get_ProjectionMatrix")
local P = sdk.get_managed_singleton("app.HIDPadManager"):call("get_mergedPad"):get_field("Device")
local M = sdk.call_native_func(sdk.get_native_singleton("via.hid.GamePad"), sdk.find_type_definition("via.hid.GamePad"), "get_MergedDevice")
return string.format("%d %d %.4f %s %s", w.w, w.h, m[1].y / m[0].x, tostring(P:get_address() == M:get_address()), tostring(coop8_split.back))"""


def ok(what, good, more=""):
    print("PASS" if good else "FAIL", what, more, flush=True)
    good or bad.append(what)


def L(code):
    good, r = v8bots.lua(C, code)
    if not good: print("lua", r)
    return str(r)


def look(): return dict(p.split("=", 1) for p in L(LOOK).split())
def more(): return L(MORE).split()
def note(): return open(os.path.join(v8bots.data_dir(C), "coop8_split_before.txt"), encoding="utf-8").read() if os.path.exists(os.path.join(v8bots.data_dir(C), "coop8_split_before.txt")) else ""


def till(f, secs):
    t = time.time()
    while time.time() - t < secs:
        if f(): return time.time() - t
        time.sleep(0.3)
    return None


def hwnd():
    h = sp.window_of(sp.copy_pids()[C])
    return h[0] if isinstance(h, tuple) else h


def front(): return sp.bring_to_front(hwnd())
def is_front(): return ctypes.windll.user32.GetForegroundWindow() == hwnd()


def to_half():
    r = L('return tostring(coop8_split_begin({ inputs = { "keyboard", "pad" }, fps = 60, light = true, sound = "p1" }))')
    ok("begun", r == "true", r)
    till(lambda: look()["window"] == "0", 5); time.sleep(1.0)
    winplace.place(C, 0, 0, 2560, 720); time.sleep(2.0)
    m, h = more(), look()
    ok("half the screen, the whole of it used", m[:2] == ["2560", "720"] and abs(float(m[2]) - 3.5556) < 0.01, " ".join(m))
    ok("its settings", (h["window"], h["view"], h["hdr"]) == ("0", "0", "0") and abs(float(h["fps"]) - 60) < 0.5 and (h["texture"], h["shadow"], h["upscale"]) == ("0", "0", "4"), str(h))


def same(a, b):
    skip = () if MODE == 0 else ("place",)
    return [f"{k}: {a[k]} -> {b.get(k)}" for k in a if k not in skip and a[k] != b.get(k)]


if KIND == "full" and sp.idle_seconds() < 45:
    sys.exit("somebody is at the PC: not now")
if look()["window"] != str(MODE):
    if MODE: front(); time.sleep(1)
    L(PRE + f'g("set_WindowMode", {MODE}) return 1'); time.sleep(4)
start, m0 = look(), more()
print("before:", start, m0)
ok("hooks: none before the first time, or it began before", True, L("return tostring(coop8_split_pad_hook) .. ' ' .. tostring(coop8_split_sound_hook)"))
if "kill" not in ARGS:
    to_half()
    if KIND == "full":                       # behind another window it waits
        other = ctypes.windll.user32.FindWindowW("Shell_TrayWnd", None); sp.bring_to_front(other); time.sleep(1.5)
        L("coop8_split_end() return 1"); time.sleep(5)
        f, h = is_front(), look(); ok("behind another window it waits", not f and h["window"] == "0", f"front {f} window {h['window']}")
        front()
    else:
        L("coop8_split_end() return 1")
    t = till(lambda: more()[4] == "false", 25)
    time.sleep(1); end, m1 = look(), more()
    ok("back, and it says so", t is not None, f"{t and round(t, 1)} s"); ok("every setting as before", not same(start, end), "; ".join(same(start, end)))
    ok("the picture and the controllers too", m0[:4] == m1[:4], " ".join(m0) + " | " + " ".join(m1)); ok("the note is empty", note() == "", note()[:60])
else:
    for n in (1, 2):
        to_half()
        subprocess.run(["taskkill", "/F", "/PID", str(sp.copy_pids()[C])], capture_output=True); time.sleep(4)
        ok(f"killed {n}: the note is there", "end=1" in note())
        subprocess.run([sys.executable, "-I", "-X", "utf8", os.path.join(HERE, "title_only.py"), C], capture_output=True)
        if n == 1: continue
        if MODE == 1: front()
        t = till(lambda: more()[4] == "false", 30); time.sleep(1); end, m1 = look(), more()
        ok("started again: every setting as before", t is not None and not same(start, end), f"{t and round(t, 1)} s; " + "; ".join(same(start, end)))
        ok("the picture too", m0[:4] == m1[:4], " ".join(m0) + " | " + " ".join(m1)); ok("the note is empty", note() == "", note()[:60])
log = open(os.path.join(v8bots.data_dir(C), "..", "..", "re2_framework_log.txt"), encoding="utf-8", errors="replace").read()
print("\n".join(l[34:200] for l in log.splitlines() if "[coop8_split]" in l and "Running" not in l)[-900:])
ok("no errors", not [l for l in log.splitlines() if "coop8" in l and "rror" in l and "Running script" not in l])
print("PASS" if not bad else f"FAIL {len(bad)}", "split live", KIND, " ".join(ARGS)); sys.exit(bool(bad))
