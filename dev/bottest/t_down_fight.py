"""t_down_fight.py (dev test, two bots, lycans.py's lycans): A's player is really taken down by the lycans (low health, no
god mode), not by a made-up game over: whatever took them down, a hit or a killing grab, the standing player's game gets
every lycan but the one whose killing grab it was (it stays with A's till A is up), B gets A up, A walks, and the lycans go by the usual rule again.
Slot 3 in third person (tps_continue.py A 3). Also: B kills a lycan while it holds A (the grab ends at once).

    python -I t_down_fight.py
"""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import grabwait  # noqa: E402
import lycans  # noqa: E402
import v8bots  # noqa: E402


def lua(c, code, t=15):
    ok, r = v8bots.lua(c, code, t)
    return (str(r) if ok else "ERR " + str(r)).strip()


def part(path, a, b):
    s = open(os.path.join(HERE, path), encoding="utf-8").read()
    i = s.index(a) + len(a)
    return s[i:s.index(b, i)]


WHO = part("t_down_handover.py", 'WHO = """', '"""')
HOOK = part("t_grab_rescue.py", 'WALK_HOOK = """', '"""')
XZ = "local p = B.player():call('get_Transform'):call('get_Position') return string.format('%.2f %.2f %.2f', p.x, p.y, p.z)"


def who(c):
    return dict(x.split("=") for x in lua(c, WHO).split() if "=" in x)


rows = []
lycans.up(lua, 2)
print(lua("A", lycans.snip("grab_rec.lua")), lua("A", HOOK))
# 1. the holder killed
for _ in range(4):
    g = grabwait.wait(lua)
    if not g:
        break
    time.sleep(0.3)
    if lua("A", grabwait.ST).startswith("-"):
        continue
    t = time.time()
    lua("B", "return B.hurt('%s', 100000)" % g[1])
    while time.time() - t < 9 and not lua("A", grabwait.ST).startswith("-"):
        time.sleep(0.1)
    dead = lua("A", "local e = coop8_enemies.tracked['%s'] return tostring(e == nil or e.dead == true or e.dc:call('get_isDead'))" % g[1])
    print("the holder killed: grab", lua("A", grabwait.LAST), "dead here:", dead)
    time.sleep(1)
    rows.append(("the holder's death frees A", time.time() - t < 2.5 and dead == "true"))
    break
# 2. taken down by them
lycans.up(lua, 3)
lua("A", "B.god_off() local dc = B.damage_controller() dc:call('setHealth(System.Single, System.Single)', 60.0, dc:call('get_maxHealth')) return 1")
t0, down = time.time(), False
while time.time() - t0 < 200:
    if int(time.time() - t0) % 10 == 0:
        lua("A", grabwait.PROVOKE)
    if lua("A", "return tostring(coop8_revive.downed)") == "true":
        down = True
        break
    time.sleep(0.3)
print("A down after %.0f s; in a grab: %s" % (time.time() - t0, lua("A", grabwait.ST)))
rows.append(("A was taken down", down))
if down:
    t1, took, a, b, last = time.time(), None, {}, {}, None
    while time.time() - t1 < 15:
        time.sleep(0.4)
        a, b = who("A"), who("B")
        common = [i for i in a if i in b]
        late = {i.split("SpawnInfo_")[-1]: a[i] + "/" + b[i] for i in common if a[i] != "held" and not (a[i] == "copy" and b[i] == "run")}
        if late != last:
            print("  %.1f s: not handed over (A/B): %s" % (time.time() - t1, late))
            last = late
        if common and not late:
            took = time.time() - t1
            break
    print("the one whose killing grab it was stays A's:", [i.split("SpawnInfo_")[-1] for i in a if a[i] == "held"])
    print("B runs the rest after", "%.1f s" % took if took else "- (A %s, B %s)" % (a, b), "|", len([i for i in a if i in b]), "lycans")
    rows.append(("the rest handed over within 3 s", took is not None and took <= 3))
    up = False
    for _ in range(40):
        p = lua("A", XZ).split()
        lua("B", "return B.warp(%s + 1.0, %s, %s)" % tuple(p))
        time.sleep(0.6)
        if lua("A", "return tostring(coop8_revive.downed)") == "false":
            up = True
            break
    dead = lua("A", "local dc = B.damage_controller() return tostring(dc:call('get_isDead')) .. ' ' .. tostring(dc:call('get_health'))")
    print("A up:", up, "dead, health:", dead)
    rows.append(("B got A up", up and dead.startswith("false")))
    lua("A", "return B.god_on()")
    time.sleep(2.5)
    left = [i for i, v in who("A").items() if v == "held"]
    rows.append(("no lycan still frozen in the kill after A is up %s" % left, not left))
    lua("A", "return B.warp(11.8, -35.0, 86.0)")
    time.sleep(2)
    p0 = [float(x) for x in lua("A", XZ).split()]
    lua("A", "_G.TRV_WALK_UNTIL = os.clock() + 2.0 return 1")
    time.sleep(2.3)
    p1 = [float(x) for x in lua("A", XZ).split()]
    d = ((p1[0] - p0[0]) ** 2 + (p1[2] - p0[2]) ** 2) ** 0.5
    print("A walks %.2f m in 2 s" % d)
    rows.append(("A walks", d > 0.4))
lua("A", "return B.god_on()")
for n, ok in rows:
    print(("ok   " if ok else "BAD  ") + n)
print("PASS" if rows and all(ok for _, ok in rows) else "FAIL")
