"""t_angie.py (two bots, fresh.sh first): Angie's hide and seek (Chapter2_3, step 1700, after the baby): she is beaten by stabs, not damage. A stabs, then B, then A:
each stab must count in both games, and the third must end it in both.   python -I -X utf8 t_angie.py"""
import re, sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
from t_boss import *  # noqa: F401,F403
from hwlib import snip
FLOW = "c02_3_Main"
def look(c, do=""):
    lua(c, f"AN_DO={do!r} return 1"); r = lua(c, snip("_angie.lua")).strip()
    m = re.search(r"count=(\d+)", r); f = re.search(FLOW + r"=(\d+)", r); p = re.search(r"at ([-\d.]+),([-\d.]+),([-\d.]+)", r)
    return {"count": m and int(m[1]), "story": f and int(f[1]), "at": p and tuple(float(v) for v in p.groups()), "raw": r}
before = saves()
if not check("both games in Chapter2_3", bool(os.environ.get("RESUME")) or meet("Chapter2_3")): raise SystemExit(1)
for c in "AB": lua(c, open("story_lib.lua", encoding="utf-8").read())
t = time.time()
while time.time() - t < 420 and look("B")["story"] < 1700:
    if lua("B", "return tostring(coop8_event_running(os.clock()))") == "true": lua("B", "return tostring(coop8_skip_scene('bot'))")
    else: lua("B", f'return SR.send_next("{FLOW}")')
    time.sleep(3)
print(f"  {time.time() - t:.0f} s: story", look("B")["story"], flush=True)
end = time.time() + 90                 # (her scene, then the search: her timer runs)
while time.time() < end and not all("sit=false" in look(k)["raw"] for k in "AB"):
    if lua("B", "return tostring(coop8_event_running(os.clock()))") == "true": lua("B", "return tostring(coop8_skip_scene('bot'))")
    time.sleep(3)
for c in "AB": print(c, look(c)["raw"][:400], flush=True)
r = look("B")["at"]
for c, dx in (("A", 1.0), ("B", -1.0)): lua(c, f"return B.warp({r[0] + dx},{r[1] + 0.1},{r[2]})")       # (both in her room first: the house loads)
time.sleep(12)
for c in "AB": print(c, look(c)["raw"][:300], flush=True)
def over(): return all((look(k)["story"] or 0) > 1700 for k in "AB")
for n, c in enumerate("ABABA", 1):
    if over(): break
    lua("AB".replace(c, ""), "return B.warp(%s,%s,%s)" % (r[0] - 6, r[1] + 0.1, r[2]))         # (the other stands off, as two players searching do)
    t0 = time.time(); on = False
    while time.time() - t0 < 40 and not over():                                             # (she hides anew: beside her, until our prompt is up)
        q = look(c)
        if q["at"]: lua(c, "return B.warp(%s,%s,%s)" % (q["at"][0] + 0.8, q["at"][1] + 0.1, q["at"][2]))
        time.sleep(1.5)
        q = look(c); on = " on=true" in q["raw"] and "stabbed=false" in q["raw"]
        if on: break
    if over(): break
    if not check(f"stab {n}: {c} gets the prompt", on, f"{time.time() - t0:.0f} s; " + q["raw"][:260]): continue
    was = {k: look(k) for k in "AB"}
    look(c, "stab"); end = time.time() + 30
    while time.time() < end:
        now = {k: look(k) for k in "AB"}
        ok = [(now[k]["story"] or 0) > 1700 or (now[k]["count"] or 0) > (was[k]["count"] or 9) for k in "AB"]
        if all(ok): break
        time.sleep(1)
    for k in "AB": print("  ", k, now[k]["raw"][:300], flush=True)
    check(f"stab {n} by {c} counts in both", all(ok), dict(zip("AB", ok)))
    time.sleep(10)
end = time.time() + 60
while time.time() < end and not all((look(k)["story"] or 0) > 1700 for k in "AB"): time.sleep(3)
check("the story goes on in both", all((look(k)["story"] or 0) > 1700 for k in "AB"), [look(k)["story"] for k in "AB"])
check("both games run", alive_now()); check("saves unchanged", saves() == before)
sys.exit(done("ANGIE"))
