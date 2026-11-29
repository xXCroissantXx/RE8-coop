"""t_enemy_flips.py (dev test, both bots): two players at similar distances from a lycan, swapping who is 2 m
nearer every 2 s for 30 s, must not hand the lycan back and forth (playtest 2026-11-29: rubberbanding).
PASS when the lycan changed hands at most 2 times in both logs together."""
import os, re, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots

EID = sys.argv[1] if len(sys.argv) > 1 else "c02_1_Farm/em1240_Farm_M_02"
RUNNER_SIDE = "A"   # any game's copy: the follower's sits on the runner's spot


def lycan_pos():
    ok, r = v8bots.lua(RUNNER_SIDE, f"local e = coop8_enemies.tracked['{EID}'] local p = e.go:call('get_Transform'):call('get_Position') return string.format('%.2f %.2f %.2f', p.x, p.y, p.z)")
    return [float(v) for v in r.split()]


def log_lines(c):
    path = os.path.join(v8bots.COPIES[c], "re2_framework_log.txt")
    with open(path, encoding="utf-8", errors="replace") as f:
        return f.readlines()


def main():
    before = {c: len(log_lines(c)) for c in "AB"}
    t_end = time.time() + 30
    flip = 0
    while time.time() < t_end:
        x, y, z = lycan_pos()            # it moves: the swap is around where it is now
        near, far = (5.0, 7.0) if flip % 2 == 0 else (7.0, 5.0)
        v8bots.lua("A", f"B.warp({x + near:.2f}, {y:.2f}, {z:.2f}) return 1")
        v8bots.lua("B", f"B.warp({x - far:.2f}, {y:.2f}, {z:.2f}) return 1")
        flip += 1
        time.sleep(2)
    time.sleep(2)
    changes = 0
    for c in "AB":
        for ln in log_lines(c)[before[c]:]:
            if EID in ln and ("follows the friend's" in ln or "nearer" in ln):
                changes += 1
                print(c, ln.strip()[12:160])
    print(("PASS" if changes <= 2 else "FAIL") + f" {changes} control changes in 30 s of players swapping 2 m nearer every 2 s (want <= 2)")
    return 0 if changes <= 2 else 1


if __name__ == "__main__":
    sys.exit(main())
