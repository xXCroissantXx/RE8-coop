"""t_mercs_areas.py (dev test, 2026-12-22): one run, two games: the shop's exit waits for both, one clock, one area finished moves both,
lines that come twice or late change nothing. Both copies in the shop of one run (t_mercs_start.py), or: python -I t_mercs_areas.py start"""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mercslib import *  # noqa: E402,F401,F403
from t_mercs_areas_lib import LEAVE, GOAL, SCORE, NEXT, clocks  # noqa: E402
if "start" in sys.argv:
    start_together(0)
for c in "AB":
    lua(c, ms.PRE); lua(c, snip("keep_unpaused.lua")); loads_on(c); lua(c, "return B.god_on()")
b, a = S("B"), S("A")
if not check("both in one shop", a.flow == b.flow == 17 and a.run == b.run and a.run not in ("nil", "own"), (b, a)):
    sys.exit(1)
f0 = int(a.floor)
# 1. one at the exit waits
lua("A", LEAVE); time.sleep(4)
b, a = S("B"), S("A")
check("one player at the exit: nobody goes", (a.flow, a.floor, b.flow, b.floor) == (17, f0, 17, f0), (b, a))
check("the host knows who waits", lua("B", "local p = coop8_mercs.peers[1] return tostring(p and p.exit)") == str(f0))
# 2. both
lua("B", LEAVE)
b, a = until("BA", lambda s: s.flow == 1 and s.floor == f0 + 1, 20)
check("both at the exit: both in the area", a.flow == b.flow == 1 and a.floor == b.floor == f0 + 1, (b, a))


# 3. one clock
time.sleep(6); d = clocks()
check("one clock", abs(d) < 0.35, f"{d:+.2f} s")
lua("B", "local t = coop8_mercs_mgr('TimeController') local _, f = MF(t, 'AdjustTimeSec') t:set_field(f, MF(t, 'AdjustTimeSec') - 8.0) return ''")
time.sleep(7); d = clocks()
check("the guest's clock goes by the host's", abs(d) < 0.35, f"{d:+.2f} s")
# 4. the guest finishes the area
lua("A", GOAL)
b, a = until("BA", lambda s: s.flow == 7, 20)
check("one player finishes the area: both have", a.flow == b.flow == 7 and a.floor == b.floor, (b, a))
sa, sb = lua("A", SCORE), lua("B", SCORE)
check("the same score", sa == sb and "nil" not in sa, (sb, sa))
time.sleep(2)
for c in "AB":
    lua(c, NEXT)
b, a = until("BA", lambda s: s.flow == 17 and s.floor == f0 + 2, 25)
check("both in the next shop", a.flow == b.flow == 17 and a.floor == b.floor == f0 + 2, (b, a))
# 5. lines from before
run = a.run
for ln in (f"merc goal {run} {f0 + 1} 100", f"merc exit {run} {f0}", "merc goal 1 2 5", "merc restart 1 0 2", "merc quit 1 0 1", "merc over 1 2"):
    lua("A", f"coop8_mercs_on_event('{ln}', 1) return 1")
time.sleep(4); a = S("A")
check("old lines change nothing", (a.flow, a.floor, a.run) == (17, f0 + 2, run), a)
# 6. both finish in the same moment
lua("A", LEAVE); lua("B", LEAVE)
b, a = until("BA", lambda s: s.flow == 1 and s.floor == f0 + 3, 20)
check("on to the next area", a.flow == b.flow == 1, (b, a))
time.sleep(2)
import threading  # noqa: E402
lua("A", "MGO = os.clock() + 1 return 1"); lua("B", GOAL); lua("A", GOAL)
until("BA", lambda s: s.flow == 7, 20); time.sleep(5)
b, a = S("B"), S("A")
check("both finish at once: one change each", a.flow == b.flow == 7 and a.floor == b.floor == f0 + 3, (b, a))
end("TMA")
