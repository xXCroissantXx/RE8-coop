"""t_headlook.py (dev test, two bots): not aiming, the friend's look turns only their body's HEAD (owner 2026-11-29: "the
body shouldn't move when the character moves their mouse only the head like in the native third person mode"):
the upper spine stays where it is, the head pitches up for a look up and turns toward the side the friend looks;
a look round past LOOK_BEHIND (the camera in front of them) leaves the head at rest.

    python -I t_headlook.py      (bot B is the friend: coop8_test_pitch / coop8_test_yaw, KS_AIM off; A reads B's body)
"""
import math, os, re, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402

PROBE = open(os.path.join(HERE, "snip", "_headlook.lua"), encoding="utf-8").read()


def read():
    ok, r = v8bots.lua("A", PROBE, 10)
    m = re.search(r"(-?[\d.]+) (-?[\d.]+) (-?[\d.]+) \| (-?[\d.]+) (-?[\d.]+) (-?[\d.]+) (-?[\d.]+)", str(r))
    if not m:
        return None
    v = [float(x) for x in m.groups()]
    return v[:3], v[3:]


def qmul(a, b):
    aw, ax, ay, az = a
    bw, bx, by, bz = b
    return (aw * bw - ax * bx - ay * by - az * bz, aw * bx + ax * bw + ay * bz - az * by,
            aw * by - ax * bz + ay * bw + az * bx, aw * bz + ax * by - ay * bx + az * bw)


def fwd_turn(h0, h1):
    # the turn D with h1 = D h0, applied to the body's forward (0, 0, 1)
    d = qmul(h1, (h0[0], -h0[1], -h0[2], -h0[3]))
    v = qmul(qmul(d, (0, 0, 0, 1)), (d[0], -d[1], -d[2], -d[3]))
    return v[1], v[2], v[3]


def at(pitch, yaw):
    v8bots.lua("B", "_G.KS_AIM = false coop8_test_pitch = %s coop8_test_yaw = %s return 1" % (pitch, yaw), 10)
    time.sleep(2.5)
    return read()


def main():
    r0 = at(0, 0)
    rp = at(0.5, 0)
    ry = at(0, 0.6)
    rb = at(0, 2.6)
    v8bots.lua("B", "coop8_test_pitch = nil coop8_test_yaw = nil return 1", 10)
    if None in (r0, rp, ry, rb):
        print("FAIL: couldn't read the friend's body"); return 1
    spine = max(max(abs(r[0][i] - r0[0][i]) for i in range(3)) for r in (rp, ry, rb))
    fp, fy, fb = fwd_turn(r0[1], rp[1]), fwd_turn(r0[1], ry[1]), fwd_turn(r0[1], rb[1])
    ok = (spine < 0.02 and fp[1] > 0.3 and abs(fp[0]) < 0.15 and fy[0] > 0.35 and abs(fy[1]) < 0.15
          and abs(fb[0]) < 0.1 and abs(fb[1]) < 0.1)
    print(("PASS" if ok else "FAIL") + (" upper spine moved %.3f m (want < 0.02); look up 0.5: head forward up %.2f, side %.2f"
          " (want up > 0.3); look +0.6 round: side %.2f, up %.2f (want side > 0.35); look behind 2.6: side %.2f, up %.2f (want ~0)"
          % (spine, fp[1], fp[0], fy[0], fy[1], fb[0], fb[1])))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
