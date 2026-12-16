"""t_kill_e2e.py (dev test, two bots in play, linked, both in slot 3): ordinary enemies brought out in both games, killed by a plain hit in
one, die in the other too, with the game's own death (not by taking its health: that is only for bosses no plain hit hurts).
    python -I t_kill_e2e.py"""
import sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
from t_boss import *  # noqa: F401,F403

LOG = {"A": "C:/RE8-coop-test2/re2_framework_log.txt", "B": "C:/RE8-coop-test/re2_framework_log.txt"}
taken = lambda c: open(LOG[c], encoding="utf-8", errors="replace").read().count("the friend's kill did nothing to")
ASLEEP = """local o = {} for id, l in pairs(coop8_enemies.live or {}) do if id:find('em1240', 1, true) and coop8_enemies.appear_of(l.info) ~= 'Inspire' then
 if l.info:call('get_isSpawned') ~= true and l.info:call('get_isCompleted') ~= true then o[#o + 1] = id end end end table.sort(o) return table.concat(o, ' ')"""
before, n0 = saves(), {c: taken(c) for c in "AB"}
for c in "AB":
    lua(c, QUIET)
    print(" ", c, "pool:", lua(c, "POOLS = '^em1240Pool$' " + snip("pool_on.lua")))
ids = [i for i in lua("A", ASLEEP).split() if i in lua("B", ASLEEP).split()]
print(len(ids), "enemies not out yet in either game")
done_n = 0
for k, i in enumerate(ids[:12]):
    if done_n >= 4:
        break
    lua("B", f"return tostring(pcall(function() coop8_enemies.live['{i}'].info:call('requestSpawn', sdk.find_type_definition('app.Spawn.SpawnStateName'):get_field('Spawn'):get_data(nil), nil) end))")
    out = False
    for _ in range(14):
        time.sleep(1); a, b = both(i)
        if a.get("out") and b.get("out") and (a.get("hp") or 0) > 1 and (b.get("hp") or 0) > 1:
            out = True; break
    if not out:
        print("  didn't come out:", i.split("/")[-1], short(a), short(b)); continue
    time.sleep(4); killer, other = ("A", "B") if done_n % 2 == 0 else ("B", "A"); done_n += 1
    lua(killer, f"return B.hurt('{i}', 99999)"); time.sleep(4)
    a, b = both(i)
    check(f"{i.split('/')[-1]}: killed in {killer}, dead in both", all(s.get("dead") or s.get("done") or not s.get("out") for s in (a, b)), (a.get("hp"), b.get("hp")))
check("some came out", done_n >= 2, done_n)
check("none by taking its health", all(taken(c) == n0[c] for c in "AB"), {c: taken(c) - n0[c] for c in "AB"})
check("saves unchanged", saves() == before)
sys.exit(done("TKILL"))
