"""t_marks.py (dev, two linked games in play): props finished in A, B told the end state: does B's save record follow? python -I t_marks.py"""
import sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
from hwlib import lua, snip  # noqa: E402
W = """MARK_WHAT = { ["sm80_092_Obex"] = "Opened", ["sm80_091_1WayLock"] = "Opened", ["sm80_394_Gate"] = "Opened",
 ["sm80_078_ElevatorLever"] = "End", ["sm83_269_WoodBaricade"] = "End", ["sm81_077_StudioGate"] = "EndFromSave", ["sm81_051_WoodDoor_01_Door_KeyOpen2"] = "EndFromSave" } """
S = snip("_markrec.lua")
rows = lambda c, do="": {w[0]: w[1:] for w in (l.split() for l in lua(c, do + W + S).splitlines()) if len(w) == 3}
time.sleep(25)            # (just loaded, a game still puts its own props back)
b0, a0 = rows("B"), rows("A")
a = rows("A", "MARK_DO = true ")
t0 = time.time()
while time.time() - t0 < 25:
    time.sleep(5); a, b = rows("A"), rows("B")
    print(f"{time.time()-t0:4.0f}s saved alike: {sum(a[k][1] == b.get(k, ['', ''])[1] for k in a)}/{len(a)}", flush=True)
    if all(a[k][1] == b.get(k, ["", ""])[1] for k in a): break
bad = 0
for k in sorted(a):
    same = a[k][1] == b.get(k, ["", ""])[1]
    bad += not same
    print("PASS" if same else "FAIL", k, "| before", a0.get(k), b0.get(k), "| A", a[k], "| B", b.get(k))
print("PASS" if a and not bad else "FAIL", f"{len(a) - bad}/{len(a)}")
