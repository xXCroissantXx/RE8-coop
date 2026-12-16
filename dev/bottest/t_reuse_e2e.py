"""t_reuse_e2e.py (dev test, two bots, loads slot 3 in both): a lycan that comes out in the body of one that died as a copy (the game keeps its
lycans in a pool) is a normal one again: its thinking isn't left off, and hits count in both games from either side (bots 2026-12-16: in
the game that had copied the dead one, no hit did anything to the next).
    python -I t_reuse_e2e.py [killer A|B]"""
import sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
from t_boss import *  # noqa: F401,F403
from load_slot import main as load

P = "c02_1_Barn_01/em1240_SpawnInfo_"
BODY = "local e = coop8_enemies.tracked['%s'] return e and string.format('%%x', e.go:get_address()) or 'none'"
OFF = "local e = coop8_enemies.tracked['%s'] local th = e and e.up:call('get_think') return tostring(th and th:get_field('IsThinkOff'))"
killer = sys.argv[1] if len(sys.argv) > 1 else "A"


def out(i, c):
    lua(c, f"return tostring(pcall(function() coop8_enemies.live['{i}'].info:call('requestSpawn', sdk.find_type_definition('app.Spawn.SpawnStateName'):get_field('Spawn'):get_data(nil), nil) end))")
    t = time.time()
    while time.time() - t < 20 and not (see("A", i).get("out") and see("B", i).get("out")):
        time.sleep(0.5)
    time.sleep(4)
    return bool(see("A", i).get("out") and see("B", i).get("out"))


before = saves()
load("B", "3"); load("A", "3"); time.sleep(14)
for c in "AB":
    lua(c, QUIET); lua(c, "BOT_WALK.follow2 = false return 1"); lua(c, "POOLS = '^em1240Pool$' " + snip("pool_on.lua"))
time.sleep(8)
first = P + "I_CallFriends"
check("the first lycan is out in both", out(first, "B"))
copier = "B" if see("B", first).get("copy") else "A"
body = lua(copier, BODY % first)
lua(killer, f"return B.hurt('{first}', 99999)"); time.sleep(5)
check("it died in both", all(not s.get("out") or s.get("dead") for s in both(first)))
i = P + "R_NewStableA_0"
check("the next is out in both", out(i, "B"))
check(f"it has the dead one's body in {copier}'s game (else this shows nothing)", lua(copier, BODY % i) == body, body)
run = "A" if not see("A", i).get("copy") else "B"
check("the game that runs it has its thinking on", lua(run, OFF % i) == "false", f"run by {run}: off = {lua(run, OFF % i)}")
for c in (copier, "A" if copier == "B" else "B", copier):
    h0 = see(c, i).get("hp") or 0
    lua(c, f"return B.hurt('{i}', 100)"); time.sleep(2.5)
    a, b = both(i)
    check(f"{c}'s hit counts in both", all((s.get("hp") or 0) < h0 - 50 for s in (a, b)), f"{h0:.0f} -> A {a.get('hp')}, B {b.get('hp')}")
check("saves unchanged", saves() == before)
sys.exit(done("TREUSE"))
