"""t_rose_power.py (dev test, two games): Rose's power on an enemy the other game runs. It must be slowed in both: the game of the
player who used it runs the enemy (as after a hit), and the other one's copy follows it slowed.
    python -I t_rose_power.py [Chapter10_2_2 -286 -23 10] [stay]"""
import sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
from hwlib import lua, snip  # noqa: E402
import ch10_pair as cp  # noqa: E402
a = [v for v in sys.argv[1:] if v != "stay"]
ch, spot = (a[0], [float(v) for v in a[1:4]]) if a else ("Chapter10_2_2", [-286.0, -23.0, 10.0])
bad = []


def check(name, ok, got=""):
    print("PASS" if ok else "FAIL", name, "|", str(got)[:240], flush=True)
    if not ok:
        bad.append(name)
    return ok


ST = """local o = {} for id, e in pairs(coop8_enemies.tracked) do if not e.dead then local ok, up = pcall(e.go.call, e.go, 'get_UpdateSelf')
o[#o + 1] = id .. '=' .. (coop8_enemies.puppets[id] and 'copy' or 'run') .. (ok and up and '' or '-') end end return table.concat(o, ' ')"""


def states(c):
    return dict(w.split("=") for w in lua(c, ST).split() if "=" in w)


def slow(c, i, do=False):
    return lua(c, f"SL_ID = '{i}' SL_DO = {'true' if do else 'false'} " + snip("_slow.lua")).strip()


if "stay" not in sys.argv:
    cp.pair(ch, spot)
    lua("A", "SN_N = 4 SN_R = 40 " + snip("_spawn_near.lua"))
    for _ in range(25):
        time.sleep(1)
        if len([i for i in states("A") if i in states("B")]) >= 2:
            break
    time.sleep(8)
for user, other in (("B", "A"), ("A", "B")):
    mine, theirs = states(user), states(other)
    pick = [i for i in mine if mine[i] == "copy" and theirs.get(i) == "run"]
    if not check(f"an enemy {other} runs and {user} follows", bool(pick), (mine, theirs)):
        continue
    i = pick[0]
    print("before", i, {c: slow(c, i) for c in "AB"})
    slow(user, i, True)
    got = []
    t = time.time()
    while time.time() - t < 3:
        got.append((round(time.time() - t, 1), slow(user, i), states(user).get(i), slow(other, i), states(other).get(i)))
        time.sleep(0.15)
    for g in got:
        print("   ", *g)
    check(f"{user} uses it: slowed there", any(float(g[1].split()[1]) < 0.9 for g in got if len(g[1].split()) == 3), got[:2])
    check(f"{user} runs it, {other} follows", any(g[2] == "run" and g[4] == "copy" for g in got))
    time.sleep(8)
print("TRP", "== PASS" if not bad else "bad: " + "; ".join(bad))
