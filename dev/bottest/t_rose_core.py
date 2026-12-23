"""t_rose_core.py (dev test, two linked games in Rose's castle with cores about): a mold core broken in one game, as the end of her power
does, is broken in the other within 4 s, each way (the players put beside it: a core sleeps with nobody near).
    python -I t_rose_core.py"""
import sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
from hwlib import lua, snip  # noqa: E402

bad = []


def check(name, ok, got=""):
    print("PASS" if ok else "FAIL", name, "|", str(got)[:240], flush=True)
    if not ok:
        bad.append(name)


def cores(c):
    out = {}
    for l in lua(c, "CORE_DO = nil " + snip("_core.lua")).splitlines():
        w = l.split()
        if len(w) == 5:
            out[(round(float(w[0]), 1), round(float(w[2]), 1))] = {"p": [float(x) for x in w[:3]], "broken": w[3] == "true", "awake": w[4] == "true"}
    return out


a, b = cores("A"), cores("B")
both = [k for k in a if k in b and not a[k]["broken"] and not b[k]["broken"]]
print("cores", len(a), len(b), "whole in both", both)
check("there are cores to break", len(both) >= 2, len(both))
turns = [("A", "B"), ("B", "A")]
for k in both:
    if not turns:
        break
    doer, other = turns[0]
    x, y, z = a[k]["p"]
    for c, d in (("A", 1.6), ("B", -1.6)):
        lua(c, f"return B.warp({x + d}, {y + .3}, {z + 1.2})")
    end, here = time.time() + 7, {}
    while time.time() < end and not all(here.get(c) for c in "AB"):      # (awake in both: one still asleep there doesn't take it)
        time.sleep(0.5)
        here = {c: cores(c).get(k, {}).get("awake") and not cores(c)[k]["broken"] for c in "AB"}
    if not all(here.values()):
        print("asleep there, another one:", k, here)
        continue
    turns.pop(0)
    print(doer, "breaks", k, lua(doer, f"CORE_DO = {{ {x}, {z} }} " + snip("_core.lua")))
    t, took = time.time(), {}
    while time.time() - t < 5 and len(took) < 2:
        for c in "AB":
            s = cores(c).get(k)
            if c not in took and (s is None or s["broken"]):
                took[c] = round(time.time() - t, 1)
        time.sleep(0.15)
    check(f"{doer} breaks the core at {k}: broken here", doer in took, took)
    check(f"{doer} breaks the core at {k}: broken in {other} too", other in took, took)
check("broken each way", not turns, turns)
print("bad: " + "; ".join(bad) if bad else "== PASS")
sys.exit(1 if bad else 0)
