"""t_mech_duel.py [rounds]: both players' mechs fire their cannon at Heisenberg at the same moment (mech_run.py out first): every real hit has
to come off his health in both games, and he must keep moving. A shell that misses counts for nothing on either side."""
import re, sys, time
sys.path.insert(0, __import__("os").path.dirname(__import__("os").path.abspath(__file__)))
from hwlib import lua, snip, check, done
F, BOSS = snip("_mech_fire.lua"), "coop8_enemies.tracked['c02_7_EnemySet_boss/em1310_SpawnInfo']"
def hp(c): return float(lua(c, "return tostring(%s.dc:call('get_health'))" % BOSS))
def hits(c):
    t = lua(c, "return table.concat(DMG_LOG or {},string.char(10))")
    return sum(float(m) for m in re.findall(r"em1310_SpawnInfo manual=false owner=pl\d+ calc=([\d.]+)", t))
def pose(c): return lua(c, "local e=%s local p=e.go:call('get_Transform'):call('get_Position') return string.format('%%.1f %%.1f',p.x,p.z)" % BOSS)
for c in "AB": lua(c, snip("_dmg_probe.lua"))
moved, before = set(), {c: hp(c) for c in "AB"}
total = 0
for n in range(int(sys.argv[1]) if len(sys.argv) > 1 else 4):
    for c in "AB": lua(c, "DMG_LOG = {}")
    was = {c: hp(c) for c in "AB"}
    for c in "AB": lua(c, 'FIRE="place" ' + F)
    time.sleep(.8)
    for c in "AB": lua(c, 'FIRE="cannon" ' + F)
    time.sleep(3)
    own, now = {c: hits(c) for c in "AB"}, {c: hp(c) for c in "AB"}
    want = own["A"] + own["B"]; total += own["A"] > 0 and own["B"] > 0
    moved.add(pose("A"))
    check("round %d: A hit %.0f, B hit %.0f" % (n + 1, own["A"], own["B"]), all(abs(was[c] - now[c] - want) <= 5 for c in "AB"), "health %s -> %s" % (was, now))
check("both hit in one round at least once", total > 0, total)
check("he keeps moving", len(moved) > 1, moved)
done("MECH DUEL")
