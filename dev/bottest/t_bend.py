"""t_bend.py (dev test, two bots): the friend's body bends at the spine by the friend's look pitch only while they AIM,
and front-to-back. Owner 2026-11-29: "both characters still have a little lean". Measured on bot A (B's body):
the bend ran whenever a weapon was in hand (a third-person camera points ~19 degrees down: bot A sent -0.33) and about
the body's front-to-back axis, so it tipped the body sideways (pitch 0.8: head 0.28 m to the side).

    python -I t_bend.py          (bot B holds the knife; snip/_knifestab.lua's aim hook in B: KS_AIM)

B sends the pitch (coop8_test_pitch) and aims or not (KS_AIM: the knife's pose); A reads where B's body's head is
from its hips, in the body's own frame (snip/_headoff.lua). B also looks round behind it (coop8_test_yaw 2.6, past
the head look's LOOK_BEHIND), so the head look rests and only a bend can move the head: not aiming, a look up turns
the head itself (t_headlook.py), ~5 cm for pitch 0.8, which this test took for a bend once the head look worked
after a load (2026-11-30; before, it was usually dead after one).
"""
import os, re, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402

HEAD = open(os.path.join(HERE, "snip", "_headoff.lua"), encoding="utf-8").read()


def head():
    ok, r = v8bots.lua("A", HEAD, 10)
    m = re.search(r"side (-?[\d.]+) up (-?[\d.]+) fwd (-?[\d.]+)", str(r))
    return tuple(float(x) for x in m.groups()) if m else None


def state(aim, pitch):
    v8bots.lua("B", "_G.KS_AIM = %s coop8_test_pitch = %s coop8_test_yaw = 2.6 return 1" % ("true" if aim else "false", pitch), 10)
    time.sleep(2.5)
    return head()


def main():
    ok, r = v8bots.lua("B", "return tostring(_G.KS_HOOKED)", 10)
    if "true" not in str(r):
        v8bots.lua("B", "KS_MODE = 'none' return 1", 10)
        v8bots.lua("B", open(os.path.join(HERE, "snip", "_knifestab.lua"), encoding="utf-8").read(), 10)
    n0, n8 = state(False, 0), state(False, 0.8)
    a0, a8 = state(True, 0), state(True, 0.8)
    v8bots.lua("B", "_G.KS_AIM = false coop8_test_pitch = nil coop8_test_yaw = nil return 1", 10)
    if None in (n0, n8, a0, a8):
        print("FAIL: couldn't read the friend's body"); return 1
    d_not = max(abs(n8[i] - n0[i]) for i in range(3))
    d_side, d_fwd = a8[0] - a0[0], a8[2] - a0[2]
    ok1 = d_not < 0.05
    ok2 = d_fwd < -0.15 and abs(d_side) < 0.1
    print(("PASS" if ok1 and ok2 else "FAIL") +
          " not aiming, pitch 0 -> 0.8: head moved %.3f m (want < 0.05: no bend); aiming, pitch 0 -> 0.8: head %.3f m"
          " sideways, %.3f m forward (want |side| < 0.1, forward < -0.15: leans back to look up)" % (d_not, d_side, d_fwd))
    return 0 if ok1 and ok2 else 1


if __name__ == "__main__":
    sys.exit(main())
