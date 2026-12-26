"""t_mercs_results.py (dev test, both games just started in a stage by t_mercs_start.py): the players on the stage's result screen.
A kills one, B two, the clock runs out: each screen shows both players with their own kills and points, the same in both games, and the
points together are what the kills gave the team. A restart starts from nothing.   python -I -X utf8 t_mercs_results.py [shots folder]"""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from t_mercs_end_lib import *  # noqa: E402,F401,F403
import subprocess
SHOW = "local r = coop8_results_shown() if not r then return 'nothing' end return tostring(r.on and r.over == 1) .. ' ## ' .. table.concat(r.rows, ' ## ') .. ' ## ' .. r.team"
MINE = "return coop8_results.me.kills .. ' ' .. coop8_results.me.points"
OUT = "local o = {} for id, e in pairs(coop8_enemies.tracked) do if not e.dead and e.dc then o[#o + 1] = id end end return table.concat(o, ' ')"
for c in "AB":
    lua(c, snip("keep_unpaused.lua")); lua(c, "return B.god_on()")
host = "B" if lua("B", "return tostring(coop8_enemies_is_host())") == "true" else "A"
check("in an area", fight("results"))
before = int(lua("A", TOTAL))
print(lua("A", snip("any_out.lua"))[:120]); time.sleep(6)
b = set(lua("B", OUT).split()); ids = [i for i in lua("A", OUT).split() if i in b]
if not check("three enemies out in both", len(ids) >= 3, ids): sys.exit(1)
for c, i in zip("ABB", ids):
    lua(c, "return tostring(B.hurt('%s', 99999))" % i); time.sleep(2.5)
team = int(lua("A", TOTAL)) - before
mine = {c: [int(v) for v in lua(c, MINE).split()] for c in "AB"}
check("A one kill, B two", mine["A"][0] == 1 and mine["B"][0] == 2, mine)
check("their points are the team's from kills", mine["A"][1] + mine["B"][1] == team > 0, (mine, team))
lua(host, "local t = coop8_mercs_mgr('TimeController') local l = t:call('get_remainTimeSec') if l > 4 then t:set_field('AdjustTimeSec', (t:get_field('AdjustTimeSec') or 0) - (l - 3)) end return 'cut'")
time.sleep(4)
check("the stage's result", to_result()); time.sleep(2)
seen = {c: lua(c, SHOW).split(" ## ") for c in "AB"}
for c, o in (("A", "B"), ("B", "A")):
    s = seen[c]
    if not check(f"{c}: two players shown", len(s) == 4 and s[0] == "true", s): continue
    me, them = [x.split(" | ") for x in s[1:3]]
    w = lambda p: [f"{mine[p][0]} kill" + ("" if mine[p][0] == 1 else "s"), f"{mine[p][1]} points"]
    check(f"{c}: our own row", me[0] == "You" and me[2:] == w(c), me)
    check(f"{c}: the friend's row", them[0] != "" and them[2:] == w(o), them)
    check(f"{c}: characters", me[1] != "" and them[1] != "", (me[1], them[1]))
check("the same line for the team", seen["A"][-1] == seen["B"][-1] and "together: 3" in seen["A"][-1], seen["A"][-1])
if len(sys.argv) > 1:
    for c in "AB":
        subprocess.run([sys.executable, "-I", "winshot.py", c, os.path.join(sys.argv[1], f"results_{c}.png"), "1.0"], capture_output=True)
print("restart", menu_call(host, RESTART))
until("AB", lambda s: s.flow in (1, 17) and s.play, 30)
r = [lua(c, MINE + " .. ' ' .. tostring(coop8_results_shown() ~= nil)") for c in "AB"]; time.sleep(2)
t = [lua(c, "return tostring(coop8_results.run == tostring(coop8_mercs.run.id)) .. ' ' .. coop8_results.me.kills .. ' ' .. tostring(coop8_results_shown() ~= nil)") for c in "AB"]
check("restarted: from nothing", t == ["true 0 false"] * 2, (r, t))
for c in "AB":
    e = [x for x in open(LOG[c], errors="replace") if "coop8_results] error" in x]
    check(f"no script errors in {c}", not e, e[:2])
print("TMR %d/%d" % (sum(RESULTS), len(RESULTS)))
