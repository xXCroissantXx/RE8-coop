"""t_mech.py (needs `mech_run.py out` just before): Heisenberg's fight in the mechs, both players, to its turn on foot:
the friend's mech is drawn, he falls under both players' shells in both games, and once he has thrown one player out, both stand on foot together."""
import sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
from hwlib import lua, snip, check, done  # noqa: E402
S, F, FORM = snip("_mech_state.lua"), snip("_mech_fire.lua"), snip("_form.lua")
def st(c):
    v = lua(c, S).split()
    return dict(step=v[0], ride=v[1] == "true", held=v[2] == "true", mech=v[3] == "true", body=v[4] == "true", hp=v[5], pos=[float(x) for x in v[6].split(",")], d=float(v[7]))
seen = {c: False for c in 'AB'}
t0, last, shots = time.time(), None, 0
while time.time() - t0 < 400:       # (~90 s; twice that with "Much tougher": 170 s cut it off as he threw a player out, 2026-12-26)
    s = {c: st(c) for c in "AB"}
    for c in 'AB': seen[c] = seen[c] or (s[c]['ride'] and s[c]['mech'] and s[c]['body'])      # (hidden while both stand on one spot)
    k = tuple((s[c]["step"], s[c]["ride"], s[c]["held"], s[c]["mech"]) for c in "AB")
    if k != last: print("%5.1f %s | %s hp %s %s" % (time.time() - t0, *k, s["A"]["hp"], s["B"]["hp"]), flush=True); last = k
    if all(not s[c]["ride"] and not s[c]["held"] and s[c]["step"] not in ("200", "nil") for c in "AB"): break
    if s["A"]["ride"] and s["B"]["ride"] and s["A"]["hp"] != "nil" and float(s["A"]["hp"]) > 9000.5:
        for c in "AB": lua(c, 'FIRE="place" ' + F)
        time.sleep(.7)
        for c in "AB": lua(c, 'FIRE="cannon" ' + F)
        shots += 1; time.sleep(1.6)
    else: time.sleep(.5)
for c in "AB": check(c + " sat in a mech and saw the friend's", seen[c])
print("volleys", shots); time.sleep(4)
s = {c: st(c) for c in "AB"}
for c in "AB":
    check(c + " is on foot at the last part", not s[c]["ride"] and float(s[c]["step"]) >= 300, s[c]); print("   ", lua(c, FORM)[:200])
d = sum((a - b) ** 2 for a, b in zip(s["A"]["pos"], s["B"]["pos"])) ** .5
check("they stand together", d < 8, "%.1f m" % d)
done("MECH")
