"""t_elevator.py (dev test, two games fresh in chapter 10_2_1: fresh.sh, ch10_pair.py Chapter10_2_1): the garden's lift at the end of Rose's 2-1, which
the story takes on to the mansion (c10_2_2_Main 50).
    python -I t_elevator.py together    both in the car, A presses: both ride, both arrive in the mansion
    python -I t_elevator.py after       B stands outside while A rides (B's lift must stay for them), then B rides alone: B arrives too"""
import sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
from hwlib import lua, snip  # noqa: E402
LIFT, MANSION = "PropsElevatorController@-241.7,-35.9,44.2", (-282.1, -23.0, -3.2)
bad = []


def feet(c):
    return [float(v) for v in lua(c, "local p = B.player():call('get_Transform'):call('get_Position') return string.format('%.2f %.2f %.2f', p.x, p.y, p.z)").split()[:3]]


def there(c):
    return sum((a - b) ** 2 for a, b in zip(feet(c), MANSION)) < 9


def check(n, ok, got=""):
    print("PASS" if ok else "FAIL", n, "|", str(got)[:240], flush=True)
    if not ok:
        bad.append(n)


def press(c):
    print("  ", c, lua(c, f'EV_DO = "{LIFT}\\tTo2F\\tinner" ' + snip("_elev3.lua")), flush=True)


def arrive(cs, s=30):
    end = time.time() + s
    while time.time() < end and not all(there(c) for c in cs):
        time.sleep(0.7)
    return all(there(c) for c in cs)


mode = sys.argv[1]
lua("A", "return B.warp(-241.4, -35.8, 44.4)")
lua("B", "return B.warp(-242.0, -35.8, 44.0)" if mode == "together" else "return B.warp(-237.8, -35.7, 44.2)")
time.sleep(4)
press("A")
if mode == "together":
    check("both arrive in the mansion", arrive("AB"), (feet("A"), feet("B")))
else:
    check("A arrives", arrive("A"), feet("A"))
    row = [l for l in lua("B", "EV_DO = nil " + snip("_elev3.lua")).splitlines() if l.startswith(LIFT)]
    check("B's lift stayed for them", row and "|-35.94|" in row[0] and "To2F=InteractCheck" in row[0], row)
    lua("B", "return B.warp(-242.0, -35.8, 44.0)")
    time.sleep(12)                                       # (A's story is well past the step that carries the player)
    press("B")
    check("B, riding alone later, arrives too", arrive("B"), feet("B"))
print("TELV", mode, "== PASS" if not bad else "bad: " + "; ".join(bad))
