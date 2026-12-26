"""t_tough_mech.py (needs `mech_run.py out` just before): one cannon shell of a player's mech on Heisenberg with each enemy strength:
the same in both games, 2/3 with "Tougher", half with "Much tougher"."""
import sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
from hwlib import lua, snip, check, done  # noqa: E402
F = snip("_mech_fire.lua")
HP = "local e = coop8_enemies.tracked['c02_7_EnemySet_boss/em1310_SpawnInfo'] return tostring(e and e.dc:call('get_health'))"
took = {}
for m in ("normal", "more", "much"):
    for c in "AB": lua(c, f"coop8_tough_set('{m}') return 1")
    time.sleep(3)
    for who in "AB":
        got = []
        for _ in range(5):
            h = [float(lua(c, HP)) for c in "AB"]
            lua(who, 'FIRE="place" ' + F); time.sleep(.7); lua(who, 'FIRE="cannon" ' + F); time.sleep(2.2)
            n = [float(lua(c, HP)) for c in "AB"]
            got.append((round(h[0] - n[0]), round(h[1] - n[1])))
        hits = [g for g in got if g[0] > 1.5]
        took[m, who] = min([g[0] for g in hits] or [0])
        print(m, who, got, flush=True)
        check(f"{m}, {who}'s shells: the same in both games", len(hits) > 0 and sum(g[0] for g in got) == sum(g[1] for g in got))
for m, want in (("more", 2 / 3), ("much", .5)):
    for who in "AB": check(f"{m}: {who}'s shell does {want:.2f} of normal", took["normal", who] > 0 and abs(took[m, who] / took["normal", who] - want) < .05, took[m, who])
for c in "AB": lua(c, "coop8_tough_set('normal') return 1")
done("TOUGH_MECH")
