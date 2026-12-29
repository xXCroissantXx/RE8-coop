"""t_doorway.py <Chapter from> <Chapter to> [x y z] (dev; both games in <from>, linked, after main_pair.py): the host walks through the doorway between two areas of the
village, then the guest. Both must be there, in the host's world, linked, each seen where they are, with no script error. x y z: where to stand so that the doorway loads."""
import re, sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
import ch_start as cs, start_pair as sp
from hwlib import lua, snip, check, done, saves
fr, to = sys.argv[1:3]; spot = [float(v) for v in sys.argv[3:6]]
CALLS = "return CCT and table.concat(CCT.log, ', ') or ''"
SEEN = "local f = coop8_ghost_where and coop8_ghost_where() return f and string.format('%.2f %.2f %.2f', f.x, f.y, f.z) or 'nil'"
ME = "local p = B.player():call('get_Transform'):call('get_Position') return string.format('%.2f %.2f %.2f', p.x, p.y, p.z)"
PAGES = {"A": "/RE8-coop-test2/", "B": "/RE8-coop-test/"}
errs = lambda: sum(l.count("rror") > 0 and "coop8_" in l and "error=-" not in l for c in PAGES.values() for l in open("C:" + c + "re2_framework_log.txt", encoding="utf-8", errors="replace"))
def trgs(c):
    o = []
    for l in lua(c, snip("_doorway_scan.lua"), 30).split("\n"):
        m = re.match(r"TRG (\S+) (\S+) (\S+) (\S+) (.*)", l)
        if m: o.append((m[1], [float(m[i]) for i in (2, 3, 4)], m[5]))
    return o
def through(c, want):
    n = lua(c, CALLS)
    for name, p, rest in trgs(c):
        if "ToChapter" in rest and "=true" in rest and f"ToChapter{want[-3]}{want[-1]}=true" not in rest: continue
        for d in ((0, .3, 0), (0, 1.2, 0), (0, -1.2, 0), (1, .3, 0), (-1, .3, 0), (0, .3, 1), (0, .3, -1)):
            lua(c, "return B.warp(%f, %f, %f)" % tuple(p[i] + d[i] for i in range(3))); time.sleep(2)
            if lua(c, CALLS) != n: print("  ", c, "through", name, p, "|", lua(c, CALLS), flush=True); return True
    print("  ", c, "no doorway asked;", trgs(c)); return False
before, e0 = saves(), errs(); host = "A" if lua("A", "return tostring(coop8_join_role())") == "host" else "B"; guest = "AB".replace(host, "")
for c in "AB":
    lua(c, "CCT = nil return B.god_on()"); lua(c, snip("cc_trace.lua"))
    if spot: lua(c, "return B.warp(%f, %f, %f)" % tuple(spot)); time.sleep(6)
print("host", host, "| doorways", trgs(host), flush=True)
if check("the host goes through", through(host, to)):
    time.sleep(12)
    for _ in range(20):
        lua(host, "return tostring(coop8_event_running(os.clock()) and coop8_skip_scene('bot'))"); time.sleep(1.5)
        if cs.state(host).get("chapter") == to and cs.state(host).get("play"): break
    sh, sg = cs.state(host), cs.state(guest)
    print("   host:", {k: sh.get(k) for k in ("chapter", "play", "flows", "x", "y", "z")}, "\n   guest:", {k: sg.get(k) for k in ("chapter", "play")}, lua(guest, "return tostring(coop8_join_role())"))
    check("the host is in the next area", sh.get("chapter") == to and sh.get("play"), sh.get("chapter")); check("the guest, not through yet, still plays", sg.get("play"), sg)
    check("the guest goes through", through(guest, to)); time.sleep(12)
    for _ in range(20):
        lua(guest, "return tostring(coop8_event_running(os.clock()) and coop8_skip_scene('bot'))"); time.sleep(1.5)
        if cs.state(guest).get("chapter") == to and cs.state(guest).get("play"): break
    time.sleep(6); sh, sg = cs.state(host), cs.state(guest)
    check("both are there", sh.get("chapter") == sg.get("chapter") == to and sg.get("play"), (sh.get("chapter"), sg.get("chapter")))
    check("at the same story step", sh.get("flows") == sg.get("flows"), (sh.get("flows"), sg.get("flows")))
    roles = [lua(c, "return tostring(coop8_join_role())") for c in "AB"]; check("still linked", sorted(roles) == ["guest", "host"], roles)
    p = [float(v) for v in lua(host, ME).split()]; lua(guest, "return B.warp(%f, %f, %f)" % (p[0] + .6, p[1] + .2, p[2])); time.sleep(4)
    for a, b in ("AB", "BA"):
        q, s = lua(a, ME).split(), lua(b, SEEN).split()
        check(f"{b} sees {a} where they are", len(s) == 3 and sum((float(q[i]) - float(s[i])) ** 2 for i in range(3)) < .2, (q, s))
    print("   doorways now:", trgs(host))
check("no script errors", errs() == e0, (e0, errs())); check("both games are up", len(sp.copy_pids()) >= 2); check("saves unchanged", saves() == before)
sys.exit(done("DOORWAY"))
