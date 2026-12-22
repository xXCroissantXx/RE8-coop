"""t_mercs_whole.py (dev test, 2026-12-22): a whole stage of The Mercenaries by all test games together: every shop and area up to the
stage's own result screen, then Quit back to the mode's menu. In a run already, or at the mode's menu with
--stage N (0-11): python -I t_mercs_whole.py [AB|ABC] [--stage N]"""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from t_mercs_end_lib import *  # noqa: E402,F401,F403
CS = "".join(a for a in sys.argv[1:] if set(a) <= set("ABC")) or "AB"
OTHERS = CS.replace("B", "")
TOTAL = "local s = coop8_mercs_mgr('ScoreManager') return tostring(s:call('get_totalScore'))"
KILLS = "local n = 0 for _, e in pairs(coop8_enemies and coop8_enemies.known or {}) do n = n + 1 end return tostring(n)"
who = 0
if "--stage" in sys.argv:
    n = int(sys.argv[sys.argv.index("--stage") + 1])
    for c in CS: lua(c, ms.PRE); loads_on(c)
    lua("B", f"local g = MU('GameFlowManager') g:call('requestLoad', {n}) g:call('StartMercenaries') return ''")
    for c in OTHERS:
        p = till(c, "return tostring(coop8_mercs.go and coop8_mercs.go.phase or coop8_mercs.run and 'in')", lambda r: r in ("pick", "load", "in"), 25)
        check(f"{c} is taken along to stage {n}", p in ("pick", "load", "in"), p)
    time.sleep(2.3)
    for c in OTHERS: press(c, "GUIRogueCharacterSelect")
    r = until(CS, lambda s: s.flow == 17 and s.play, 40); check("all in the shop, in one run", all(s.flow == 17 for s in r) and len({s.run for s in r}) == 1, r)
end_t = time.time() + 100
for c in CS:
    lua(c, ms.PRE); lua(c, snip("keep_unpaused.lua")); loads_on(c); lua(c, "return B.god_on()")
while time.time() < end_t:
    ss = until(CS, lambda s: s.flow in (1, 17, 12) and (s.play or s.flow == 12), 25)
    fl = [s.flow for s in ss]
    if all(f == 12 for f in fl): break
    if len(set(fl)) > 1 or len({s.floor for s in ss}) > 1:
        time.sleep(3); ss = [S(c) for c in CS]
        if not check("together", len({s.flow for s in ss}) == 1 and len({s.floor for s in ss}) == 1, ss): break
        continue
    if fl[0] == 17:
        fr = ss[0].floor; time.sleep(1.2)
        for c in CS: lua(c, LEAVE)
        r = until(CS, lambda s: s.flow == 1, 20)
        if not check(f"from the shop {fr:.0f} into the area", all(s.flow == 1 for s in r) and len({s.floor for s in r}) == 1, r): break
    elif fl[0] == 1:
        time.sleep(3.5); fr = ss[0].floor
        t = [S(c).left for c in CS]; check(f"area {fr:.0f}: one clock", max(t) - min(t) < 1.0, t)
        c = CS[who % len(CS)]; who += 1; lua(c, GOAL)         # (each finishes one in turn)
        r = until(CS, lambda s: s.flow in (7, 12), 15)
        if not check(f"area {fr:.0f}: finished by {c}, over for all", all(s.flow in (7, 12) for s in r), r): break
        time.sleep(1.0); t = [lua(c, TOTAL) for c in CS]; check("one score", len(set(t)) == 1, t)
        for c in CS:
            if S(c).flow == 7: lua(c, NEXT)
        time.sleep(1.5)
r = until(CS, lambda s: s.flow == 12, 20)
if check("the stage's own result for all", all(s.flow == 12 for s in r), r):
    time.sleep(6); menu_call("B", QUIT)
    n = boxes_ok(CS, lambda: all(lua(c, "return tostring(coop8_mercs_menu())") == "true" for c in CS), 40); print("    messages answered:", n)
    m = [lua(c, "return tostring(coop8_mercs_menu())") for c in CS]
    check("the host quits: all at the mode's menu", set(m) == {"true"}, m)
end("TMW")
