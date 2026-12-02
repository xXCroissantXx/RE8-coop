"""t_gesture_smooth.py (dev test, two bots, A draws B; any save where A sees B): the friend's arms around the reach
gesture (owner 2026-12-01: "when he opens the closet doors"). A friend opening or closing a door, drawer, cabinet
or closet they stand at, or picking something up, plays General_613_TouchDoor_Start 3160 for 1 s on their body's
arms layer (coop8_world.lua, coop8_gimmicks.lua). With no gun in hand the friend sends "wpose -" (arms layer
off), and v0.5.5 switched that layer fully on for the gesture and off after it, in one frame each: 88.8 / 87.6
degrees here. v0.5.6 fades it (in 0.15 s, out 0.3 s): worst 12.0 degrees in a frame at the bots' ~120 fps
(2026-12-01). The friend's events are stood in for inside A (coop8_ghost_upper / coop8_ghost_gesture, the
calls the "wpose" and "fsm" handlers make); B only stands there.
Arms around the reach gesture (doors, drawers: coop8_ghost_gesture 3160, 1 s) on the friend's body, as A draws B.
A records B's body every frame just before drawing (pose_rec.lua, ghost); meanwhile, in A:
  t0+0.5  coop8_ghost_upper(nil)        the arms' pose off (as "wpose -"): should fade out (0.3 s)
  t0+2.0  coop8_ghost_gesture(3160, 1)  should fade in (0.15 s), and out again when it ends (no pose under it)
  t0+4.5  coop8_ghost_upper(clip, bt)   B's own arm pose back: should fade in (0.3 s)
  t0+6.5  layer 1 BlendRate 0.0 at once, t0+7.5 back to 1.0 at once: the old instant switch, for contrast
Per frame: the biggest one-frame turn of an arm joint, scaled to a 1/120 s frame when the frame took longer (the bots'
rate when the 15-degree line was set). A long frame moves every animation on screen further, the friend's arms too:
at 73-76 fps, with a 216 ms freeze, the fade-in reached 17.5 and 28.2 degrees in a frame (the second right after
the freeze), 7.6-8.7 scaled; the instant switch 86-87, 27-34 scaled (bots, 2026-12-01). PASS: no frame over 15 degrees
(scaled) in the first three windows, and the instant switch shows a jump over 15 (the measure can see one).
    python -I t_gesture_smooth.py
"""
import os, sys, time
BT = sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, BT)
import v8bots  # noqa: E402
import t_jack_smooth as T  # noqa: E402


def lua(c, code, t=15):
    ok, r = v8bots.lua(c, code, t)
    return (str(r) if ok else "ERR " + str(r)).strip()


L1 = ("local g = coop8_ghost_body() local mo = g:call('getComponent(System.Type)', sdk.typeof('via.motion.Motion')) "
      "local l = mo:call('getLayer', 1) ")
state = lua("A", L1 + "return string.format('%d %d %.2f', l:call('get_MotionID'), mo:call('get_TargetBankType'), l:call('get_BlendRate'))")
print("B's arms in A before:", state)
clip, bt, br = state.split()
jl = "{" + ",".join("'%s'" % j for j in T.JOINTS) + "}"
print(lua("A", "POSE_REC_MODE = 'ghost' POSE_REC_JOINTS = %s POSE_REC_SECS = 10 return 1" % jl))
print(lua("A", open(os.path.join(BT, "pose_rec.lua"), encoding="utf-8").read()))
marks = []


def at(delay, label, code):
    time.sleep(delay)
    r = lua("A", code + " return string.format('%.4f', os.clock())")
    marks.append((float(r) if r.replace(".", "").isdigit() else None, label))
    print(label, r)


at(0.5, "arms off", "coop8_ghost_upper(nil)")
at(1.5, "gesture", "coop8_ghost_gesture(3160, 1.0)")
at(2.5, "arms back", "coop8_ghost_upper(%s, %s)" % (clip, bt))
at(2.0, "instant off", L1 + "l:call('set_BlendRate', 0.0)")
at(1.0, "instant on", L1 + "l:call('set_BlendRate', 1.0)")
time.sleep(1.2)
print(lua("A", "POSE_REC.done = true return 'stopped'"))
print("B's arms in A after:", lua("A", L1 + "return string.format('%d %d %.2f', l:call('get_MotionID'), mo:call('get_TargetBankType'), l:call('get_BlendRate'))"))
rows, i = [], 1
while True:
    r = lua("A", "local t = {} for k = %d, math.min(%d, #POSE_REC.rows) do t[#t + 1] = POSE_REC.rows[k] end return #POSE_REC.rows .. '#' .. table.concat(t, ';')" % (i, i + 299), 30)
    total, _, body = r.partition("#")
    if body: rows.extend(body.split(";"))
    i += 300
    if not total.isdigit() or i > int(total): break
A = T.parse(rows, len(T.JOINTS))
arms = range(3, 9)
NOMINAL = 1 / 120.0
steps = []   # (time, the frame's biggest arm turn, scaled to a 1/120 s frame, frame time)
for k in range(1, len(A)):
    dt = A[k]["t"] - A[k - 1]["t"]
    turn = max(T.qangle(A[k - 1]["q"][j], A[k]["q"][j]) for j in arms)
    steps.append((A[k]["t"], turn, turn * min(1.0, NOMINAL / dt) if dt > 0 else turn, dt))
dts = sorted(s[3] for s in steps)
print("%d frames, median frame %.1f ms; still before: worst %.1f" % (len(A), dts[len(dts) // 2] * 1000 if dts else 0,
      max([s[2] for s in steps if marks[0][0] and s[0] < marks[0][0]] or [0])))
ok = True
for n, (t0, label) in enumerate(marks):
    t1 = marks[n + 1][0] if n + 1 < len(marks) else t0 + 1.2
    w = [s for s in steps if t0 <= s[0] < t1]
    raw = max([s[1] for s in w] or [0])
    worst = max([s[2] for s in w] or [0])
    big = sum(1 for s in w if s[2] > 15)
    print("%-12s %3d frames: worst one-frame arm turn %5.1f deg per 1/120 s (%5.1f in a frame), frames over 15: %d" % (
        label, len(w), worst, raw, big))
    if label.startswith("instant"):
        if label == "instant off" and worst <= 15: ok = False
    elif big: ok = False
print("PASS" if ok else "FAIL")
