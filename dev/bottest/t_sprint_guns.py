"""t_sprint_guns.py (dev test, one third-person bot in play, no keys): the stop from a sprint with each weapon in hand is as short as first person's.
    python -I -X utf8 t_sprint_guns.py A [X,Y,Z,HEADING] ri3036 ri3050 ...   (names: snip/_guns_all.lua; one the game hasn't loaded here says SKIP)"""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import stop_probe as sp  # noqa: E402
c, a = sys.argv[1], sys.argv[2:]
LANE = (13.64, -35.25, 90.53, 132.5)
if "," in a[0]: LANE = tuple(float(v) for v in a.pop(0).split(","))
GUN = open(os.path.join(HERE, "snip/_guns_in.lua"), encoding="utf-8").read()
bad = 0
sp.lua(c, sp.read("bot_prelude.lua"), 30)
for g in a:
    sp.lua(c, f"GI_NAME = '{g}' " + GUN); time.sleep(2.6)
    out = sp.lua(c, "return table.concat(GI.out, ' ; ')")
    if "item nil" in out: print("SKIP", g, "not loaded in this place"); continue
    r = [sp.run(c, "sprint", *LANE, hold=h) for h in (2.0, 2.35)]
    for q in r:
        ok = q is not None and q["stop_m"] < 0.62
        bad += not ok
        k = q and sp.lua(c, "return tostring(STOP.clips['%d:%d'])" % tuple(q["rows"][q["rel"] + 3][4:6]))
        print("PASS" if ok else "FAIL", g, out.split("/")[-1], "|", q and "%.2f m at %.2f m/s, clip %s" % (q["stop_m"], q["top"], k), flush=True)
# (the clip's name says which weapon is in hand: ShotgunP, Magnum, Throwbomb, Mine ...)
print("FAILED" if bad else "ALL PASS")
sys.exit(1 if bad else 0)
