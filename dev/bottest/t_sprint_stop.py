"""t_sprint_stop.py (dev test, ~70 s, two bots in play in slot 3's room, A third person, B first person, no keys): a third-person sprint stops as far on
as a first-person one, whichever foot is in front (owner 2026-12-27 "Fix both"; before: 1.1 m or 1.8 m against 0.46 m).
    python -I -X utf8 t_sprint_stop.py [third-person copy] [first-person copy]"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import stop_probe as sp  # noqa: E402
LANE = (13.64, -35.25, 90.53, 132.5)
T, F = (sys.argv[1:3] + ["A", "B"])[:2]
bad = 0


def check(what, ok, more=""):
    global bad
    bad += not ok
    print(("PASS " if ok else "FAIL ") + what + (" - " + more if more else ""), flush=True)


for c in (T, F): sp.lua(c, "return B and B.warp and B.warp(26.75, -34.33, 89.45) or 'no'")      # (off the lane)
first = [sp.run(F, "sprint", *LANE, hold=h) for h in (2.2, 2.45)]
sp.lua(F, "return B.warp(26.75, -34.33, 89.45)")
third = [sp.run(T, "sprint", *LANE, hold=h) for h in (2.0, 2.2, 2.35, 2.5)]
check("both views were measured", all(first + third) and all(abs(r["top"] - 4.12) < 0.15 for r in first + third), str([r and round(r["top"], 2) for r in first + third]))
if all(first + third):
    goal = sum(r["stop_m"] for r in first) / len(first)
    clips = {int(r["rows"][r["rel"] + 3][5]) for r in third}
    check("both end clips (left and right foot) were seen", len(clips) >= 2, str(clips))
    for r in third: check("third person stops where first person does", abs(r["stop_m"] - goal) < 0.12, f"{r['stop_m']:.2f} m, first person {goal:.2f} m, clip {r['rows'][r['rel'] + 3][5]:.0f}")
    for r in third:      # (at rest: hardly anything after half a second)
        i = next(j for j in range(r["rel"], len(r["rows"])) if r["rows"][j][0] - r["rows"][r["rel"]][0] >= 0.5)
        a, b = r["rows"][i], r["rows"][-1]
        left = ((a[2] - b[2]) ** 2 + (a[3] - b[3]) ** 2) ** 0.5
        check("it stands after half a second", left < 0.08, f"{left:.2f} m to go")
print("FAILED" if bad else "ALL PASS")
sys.exit(1 if bad else 0)
