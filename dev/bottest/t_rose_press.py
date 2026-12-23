"""t_rose_press.py (dev test, two games in play in the same place of Rose's story): every switch, lock and lever loaded that waits for a
press in its own game: pressed in A (or B, in turn), its state in the other game.   python -I t_rose_press.py [name part]"""
import sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
from hwlib import lua, snip  # noqa: E402
part = sys.argv[1] if len(sys.argv) > 1 else ""


def states(c):
    return {l.split("\t")[0]: l.split("\t")[1:] for l in lua(c, "PR_DO = nil " + snip("_press.lua")).splitlines() if "\t" in l}


a, b = states("A"), states("B")
print(len(a), "in A,", len(b), "in B; different at the start:", [k for k in a if k in b and a[k][0] != b[k][0]])
bad, n = [], 0
for i, k in enumerate(k for k in sorted(a) if part in k and k in b):
    node, kind, par = a[k]
    if kind == "item" or node != "InteractCheck":
        print("   --", k, node, kind, par)
        continue
    who, other = ("A", "B") if n % 2 == 0 else ("B", "A")
    n += 1
    x, y, z = (float(v) for v in k.split("@")[1].split(","))
    for c in "AB":
        lua(c, f"return B.warp({x + 0.8}, {y + 0.2}, {z + 0.8})")
    time.sleep(2.5)
    got = lua(who, f"PR_DO = '{k}' PR_GOT = nil " + snip("_press.lua"))
    t, last = time.time(), None
    while time.time() - t < 9:
        last = (states(who).get(k, ["gone"])[0], states(other).get(k, ["gone"])[0])
        if last[0] == last[1] != "InteractCheck":
            break
        time.sleep(0.5)
    ok = last[0] == last[1]
    print("PASS" if ok and last[0] != "InteractCheck" else "SAME" if ok else "FAIL", f"{k} pressed in {who} ({got}):", last, par, flush=True)
    if not ok:
        bad.append(k)
print("TRPR", "== PASS" if not bad else "bad: " + "; ".join(bad))
