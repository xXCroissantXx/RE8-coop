"""dup_ids.py (dev only): do both copies name the enemies' spawn points the same way? (repeated names are numbered)"""
import sys
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
from hwlib import lua, snip
a, b = (lua(c, snip("_dup_ids.lua")).strip().split("\n") for c in "AB")
print("A", a[0]); print("B", b[0])
da, db = (dict(l.rsplit(" @", 1) for l in x[1:]) for x in (a, b))
bad = [(k, da[k], db[k]) for k in da if k in db and da[k] != db[k]]
print("in both:", len(set(da) & set(db)), " same name, another place:", len(bad), " same order:", a[1:] == b[1:])
for x in bad[:12]: print("  ", *x)
