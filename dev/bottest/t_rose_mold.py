"""t_rose_mold.py (dev test, two linked games in a chapter of Shadows of Rose with mold that can spread): mold spread over an area in one
game (the game's own call, as its trigger zones make it) spreads in the other within 4 s, each way; asked twice it is sent once.
    python -I t_rose_mold.py [Chapter10_1]        (a chapter: starts it in both first)"""
import sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
from hwlib import lua, snip  # noqa: E402

LIST = "MOLD_DO = nil " + snip("_mold.lua")
bad = []


def check(name, ok, got=""):
    print("PASS" if ok else "FAIL", name, "|", str(got)[:240], flush=True)
    if not ok:
        bad.append(name)


def molds(c):
    out = {}
    for l in lua(c, LIST).splitlines():
        w = l.split()
        if len(w) == 5 and w[0] == "M":
            out[w[1]] = {"name": w[2], "spread": w[3] == "true", "on": w[4] == "true"}
    return out


if len(sys.argv) > 1:
    import ch10_pair
    if not ch10_pair.pair(sys.argv[1]):
        sys.exit("no pair")
a, b = molds("A"), molds("B")
free = [k for k in a if k in b and not a[k]["spread"] and not b[k]["spread"] and a[k]["on"] and b[k]["on"]]
print("mold patches", len(a), len(b), "still to spread in both", len(free))
check("there is mold to spread", len(free) >= 2, len(free))
for k, (doer, other) in zip(free, (("A", "B"), ("B", "A"))):
    lua(doer, f"MOLD_DO = '{k}' " + snip("_mold.lua"))
    t, took = time.time(), None
    while time.time() - t < 4 and took is None:
        if molds(other).get(k, {}).get("spread"):
            took = round(time.time() - t, 1)
        time.sleep(0.2)
    check(f"{doer} spreads {a[k]['name']}: spread in {other} too", took is not None, took)
for c in "AB":
    n = lua(c, "return tostring(coop8_rose and coop8_rose.mold_sent)")
    check(f"{c} told it once", n.strip() == "1", n)
print("bad: " + "; ".join(bad) if bad else "== PASS")
sys.exit(1 if bad else 0)
