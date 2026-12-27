"""t_split_picture.py (dev, a running split-screen copy: COOP8_SPLIT): the picture fills each window shape, and the frame rate is held.
    python -I -X utf8 t_split_picture.py B [folder for pictures]"""
import os, subprocess, sys, time
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import v8bots, winplace  # noqa: E402
C, SHOTS = sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else None
LOOK = """local v = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_MainView")
local s, w, c = v:call("get_Size"), v:call("get_WindowSize"), v:call("get_PrimaryCamera")
local m, r = c:call("get_ProjectionMatrix"), sdk.get_native_singleton("via.render.Renderer")
local rt = sdk.find_type_definition("via.render.Renderer")
return string.format("%d %d %d %d %.4f %.4f %s %s %s", s.w, s.h, w.w, w.h, m[1].y / m[0].x, c:call("get_FOV"), tostring(sdk.call_native_func(r, rt, "get_FullScreenMode")),
    tostring(sdk.call_native_func(r, rt, "get_HDRMode")), tostring(sdk.find_type_definition("via.Application"):get_method("get_MaxFps"):call(nil)))"""
FRAMES = "SPLIT_FR = SPLIT_FR or 0 if not SPLIT_FRH then SPLIT_FRH = true re.on_frame(function() SPLIT_FR = SPLIT_FR + 1 end) end return string.format('%d %.3f', SPLIT_FR, os.clock())"
bad = []
for w, h in ((1280, 1440), (2560, 720), (2560, 1440)):
    winplace.place(C, 0, 0, w, h)
    time.sleep(3)
    r = v8bots.lua(C, LOOK)[1].split()
    sw, sh, ww, wh, aspect = int(r[0]), int(r[1]), int(r[2]), int(r[3]), float(r[4])
    a = v8bots.lua(C, FRAMES)[1].split(); time.sleep(4); b = v8bots.lua(C, FRAMES)[1].split()
    fps = (int(b[0]) - int(a[0])) / (float(b[1]) - float(a[1]))
    ok = (ww, wh) == (w, h) and (sw, sh) == (w, h) and abs(aspect - w / h) < 0.01 and fps <= 62 and r[6:8] == ["false", "false"]
    print("PASS" if ok else "FAIL", f"{w}x{h}", " ".join(r), f"fps {fps:.1f}")
    ok or bad.append((w, h))
    if SHOTS:
        subprocess.run([sys.executable, "-I", os.path.join(HERE, "winshot.py"), C, os.path.join(SHOTS, f"pic_{w}x{h}.png"), "0.5"], capture_output=True)
print("PASS" if not bad else "FAIL", "split picture"); sys.exit(bool(bad))
