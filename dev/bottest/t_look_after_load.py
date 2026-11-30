"""t_look_after_load.py (dev test, two bots): after this game loads a save, the friend's body still turns its head, and
the head look doesn't throw on the old body's joints.

Found 2026-11-30 (bots, v0.4.2): the head look's and aim bend's joint lists were made once and dropped only while the
friend's body wasn't ready, and since faf64d9 that code doesn't run during a load at all. A load here builds the
friend's body again, so afterwards every frame turned the OLD body's joints: "Internal game exception ... for
via.Joint.set_LocalRotation" about 120 times a second (bot A's log: 29000 lines in 45 min), the head not turning,
until the friend restarted.

    python -I t_look_after_load.py      (bot B is the friend: coop8_test_yaw / coop8_test_pitch; bot A loads slot 3)

PASS: in the RELOAD_WATCH s after A's load, with B looking to the side, A's log has no set_LocalRotation exception and
the head look's joints were looked up again ("head look: 2 joints" after the load).
"""
import os
import re
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402

RELOAD_WATCH = 10.0
LOG_A = os.path.join(v8bots.COPIES["A"], "re2_framework_log.txt")


def lua(c, code):
    ok, r = v8bots.lua(c, code, 15)
    return str(r) if ok else "ERROR " + str(r)


def main():
    # B looks well to the side and a little up (not aiming): A's copy of B's body turns its head every frame
    lua("B", "_G.KS_AIM = false coop8_test_yaw = 0.8 coop8_test_pitch = 0.2 return 1")
    time.sleep(3)
    pre = lua("A", "local b, l = coop8_ghost_bend_state() return tostring(l and l.list ~= nil) .. ' ' .. tostring(l and l.yaw)")
    if not pre.startswith("true"):
        lua("B", "coop8_test_yaw = nil coop8_test_pitch = nil return 1")
        print("SKIP setup: A's copy of B's body isn't turning its head (look list, yaw: %s)" % pre)
        return 0
    start = os.path.getsize(LOG_A)
    r = subprocess.run([sys.executable, "-I", os.path.join(HERE, "load_slot.py"), "A", "3", "tps"], capture_output=True, text=True,
                       timeout=300)
    loaded = (r.stdout.strip().splitlines() or ["?"])[-1]
    time.sleep(RELOAD_WATCH)
    lua("B", "coop8_test_yaw = nil coop8_test_pitch = nil return 1")
    with open(LOG_A, "rb") as f:
        f.seek(start)
        text = f.read().decode("utf-8", "replace")
    loads = text.count("hello sent (our game loaded)")
    throws = len(re.findall(r"set_LocalRotation", text))
    relooked = len(re.findall(r"\[coop8_ghost\] head look: \d+ joints", text))
    post = lua("A", "local b, l = coop8_ghost_bend_state() return tostring(l and l.list ~= nil) .. ' ' .. tostring(l and l.yaw)")
    ok = loads >= 1 and throws == 0 and relooked >= 1
    print(("PASS" if ok else "FAIL") + ": after A's load (%d 'our game loaded'), %d set_LocalRotation exception line(s), head look looked up "
          "again %d time(s); look list, yaw now: %s (want 1+, 0, 1+) | %s" % (loads, throws, relooked, post, loaded[-90:]))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
