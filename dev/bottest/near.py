"""near.py (dev only): the trees near a place in both games, and which differ: python -I near.py x y z r"""
import sys
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
from hwlib import lua, snip  # noqa: E402


def near(c, x, y, z, r):
    t = lua(c, f"NEAR_X, NEAR_Y, NEAR_Z, NEAR_R = {x}, {y}, {z}, {r} " + snip("_near_trees.lua"))
    return dict(l.rsplit("=", 1) for l in t.splitlines() if "=" in l)


if __name__ == "__main__":
    a = {c: near(c, *sys.argv[1:5]) for c in "AB"}
    for k in sorted(set(a["A"]) | set(a["B"])):
        v = [a[c].get(k, "gone") for c in "AB"]
        print("  " if v[0] == v[1] else "!!", k, v[0] if v[0] == v[1] else " A:%s  B:%s" % tuple(v))
