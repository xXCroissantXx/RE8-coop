"""t_barn_aggro.py (dev test, two bots, the barn fight save): who a lycan goes for (owner 2026-12-01, choosing: the
nearest player, switching sooner, "plus a lycan you shoot turns on you for a few seconds, so you can pull one off your
friend"). A lycan attacks the player whose game runs it; so a hit hands it to the hitter's game.
Load the barn fight first (load_slot.py A latest tps, load_slot.py B latest tps). The story is pushed to the attack;
B parks 24 m away, so A's game runs the lycans near A and B's follows them. A lycan on the ground B follows is
picked, near A; B's player is put 8 m from it, beyond it from A's.
ONE: B's player hits it (2% of its health). TWO: 5.5 s later A's player hits it. THREE: once A's claim is over (6 s),
A's player is moved 12 m further from it and B's put 1.5 m from it.
PASS: after B's hit, B's game runs it and A's follows within 1.5 s; A's game doesn't take it back for the next 3.5 s
though A's player is nearer (B's claim holds 6 s); (B's game then hits it again by 1 from B's player, its AI on - the hit
itself landed on B's copy, its AI off - so it takes B for its attacker; whether it comes is its own part in the fight);
after A's hit, A's game runs it again within 1.5 s; with B's player 1.5 m from it and A's 3 m+ farther, B's game runs
it within 2.5 s (the nearest: 3 m nearer for 1 s; was 6 m for 1.5 s).

    python -I t_barn_aggro.py
"""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402


def lua(c, code, t=15):
    ok, r = v8bots.lua(c, code, t)
    return (str(r) if ok else "ERR " + str(r)).strip()


WHERE = "local n = 0 for id in pairs(coop8_enemies.tracked) do if id:find('c02_1_Barn_01/', 1, true) then n = n + 1 end end return tostring(B.state():find('/Chapter2/', 1, true) ~= nil) .. ' ' .. n"
for c in "AB":
    w = lua(c, WHERE).split()
    if len(w) != 2 or w[0] != "true" or int(w[1]) < 1:
        print("%s isn't in the barn fight (Chapter2, the barn's lycans out): %s - load it again (load_slot.py %s latest tps)" % (c, w, c))
        sys.exit(2)
OUT = "local o = {} for id, e in pairs(coop8_enemies.tracked) do if not e.dead and id:find('c02_1_Barn_01/', 1, true) then o[#o + 1] = id:match('SpawnInfo_(.+)$') end end table.sort(o) return table.concat(o, ' ')"
out_a, out_b = lua("A", OUT), lua("B", OUT)
if out_a != out_b:
    print("SKIP the two games don't have the same lycans out after this load (A: %s | B: %s): the enemy state kept across a load, not this test" % (out_a, out_b))
    sys.exit(3)
print(lua("A", "B.god_on() coop8_enemies.friend_done = {} if BOT_WALK then BOT_WALK.follow2 = false end if BOT_FIGHT then BOT_FIGHT.on = false end return 'A ' .. B.state()"))
print(lua("B", "B.god_on() coop8_enemies.friend_done = {} if BOT_WALK then BOT_WALK.follow2 = false end if BOT_FIGHT then BOT_FIGHT.on = false end return 'B ' .. tostring(B.warp(-10.0, -45.2, 160.0))"))
print(lua("A", "local m = sdk.get_managed_singleton('app.LevelFlowManager') return 'push: ' .. tostring(pcall(m.call, m, 'sendNextNode', 'c02_1_BarnMain'))"))
# a lycan B follows, A runs, not held, on the ground (a roof lycan keeps to its roof till the fight sends it), nearest
# A's player
NEAR_A = """local me = B.player():call('get_Transform'):call('get_Position')
local best, bd = nil, 1e9
for id, e in pairs(coop8_enemies.tracked) do
  if not e.dead and not coop8_enemies.puppets[id] then
    local ok, p = pcall(function() return e.go:call('get_Transform'):call('get_Position') end)
    if ok and p and p.y > -90 and p.y < -44 then
      local d = math.sqrt((p.x - me.x) ^ 2 + (p.y - me.y) ^ 2 + (p.z - me.z) ^ 2)
      if d < bd then best, bd = id, d end
    end
  end
end
return tostring(best)"""
pick, t_wait = None, time.time()
while pick is None and time.time() - t_wait < 40:
    time.sleep(1.0)
    cands = lua("B", "local o = {} for id, pp in pairs(coop8_enemies.puppets) do if pp.s and pp.root and not pp.ep_buf then o[#o + 1] = id end end return table.concat(o, ' ')").split()
    near = lua("A", NEAR_A)
    if near in cands:
        pick = near
print("waited %.0f s for a lycan both ways" % (time.time() - t_wait))
if not pick:
    print("SKIP no lycan near A that A's game runs and B's follows, not held, within 40 s - load again")
    sys.exit(3)
print("lycan: " + pick)
STATE = """local id = %r
local e = coop8_enemies.tracked[id]
if not e then return 'gone' end
local pp = coop8_enemies.puppets[id]
local me = B.player():call('get_Transform'):call('get_Position')
local p = e.go:call('get_Transform'):call('get_Position')
local ok, jk = pcall(function() return e.go:call('getComponent(System.Type)', sdk.typeof('via.motion.Motion')):call('getLayer', 0):call('get_Jacked') end)
return string.format('%%s %%.2f %%.2f %%.2f %%.2f %%s %%s', tostring(pp ~= nil and pp.e == e), math.sqrt((p.x-me.x)^2+(p.y-me.y)^2+(p.z-me.z)^2), p.x, p.y, p.z, tostring(e.dead),
  tostring((ok and jk == true) or (pp ~= nil and pp.ep_buf ~= nil)))""" % pick


def state(c):
    w = lua(c, STATE).split()
    if len(w) != 7:
        return None
    # held: in a grab (an event drives it there; on a copy, its grab pose comes in)
    return dict(copy=w[0] == "true", d=float(w[1]), p=(float(w[2]), float(w[3]), float(w[4])), dead=w[5] == "true", held=w[6] == "true")


def grabbed(rows):
    # (a lycan holding a player in a grab isn't handed over, by design: such a phase isn't judged)
    return any((a and a["held"]) or (b and b["held"]) for _, a, b in rows)


def watch(secs, rows, t0):
    end = time.time() + secs
    while time.time() < end:
        a, b = state("A"), state("B")
        rows.append((time.time() - t0, a, b))
        time.sleep(0.2)


mx = float(lua("B", "return tostring(coop8_enemies.tracked[%r].dc:call('get_maxHealth'))" % pick))
# B's player 8 m from it, on A's side's far side (A's player stays nearer: A's game keeps running it)
sa0 = state("A")
pa0 = [float(x) for x in lua("A", "local p = B.player():call('get_Transform'):call('get_Position') return string.format('%.3f %.3f %.3f', p.x, p.y, p.z)").split()]
if sa0:
    lx, ly, lz = sa0["p"]
    vx, vz = lx - pa0[0], lz - pa0[2]
    n0 = max(0.1, (vx * vx + vz * vz) ** 0.5)
    print("B 8 m from it: " + lua("B", "return tostring(B.warp(%f, %f, %f)):sub(1, 40)" % (lx + vx / n0 * 8, ly, lz + vz / n0 * 8)))
    time.sleep(1.5)
rows = []
results = []
s0 = state("B")
print("before: B follows it: %s, A runs it: %s, %.1f m from B's player" % (s0 and s0["copy"], not (state("A") or {}).get("copy", True), s0["d"] if s0 else -1))
t0 = time.time()
print("ONE, B hits it: " + lua("B", "return B.hurt(%r, %f)" % (pick, mx * 0.02)))
watch(5.5, rows, t0)
took = next((t for t, a, b in rows if a and b and not b["copy"] and a["copy"]), None)
if grabbed(rows[:8]):
    print("ONE not judged: it held A's player in a grab when B hit it (not handed over then, by design)")
else:
    results.append(("ONE: B's game runs it, A's follows, within 1.5 s (after %s s)" % ("never" if took is None else "%.2f" % took), took is not None and took <= 1.5))
    held = took is not None and all(a and a["copy"] for t, a, b in rows if took + 0.3 <= t <= took + 3.5)
    if took is not None and grabbed([r for r in rows if took + 0.3 <= r[0] <= took + 3.5]):
        print("ONE (kept) not judged: it grabbed a player meanwhile")
    else:
        results.append(("ONE: A's game doesn't take it back for 3.5 s though A's player is nearer", held))
d_start = rows[0][2]["d"] if rows and rows[0][2] else None
d_end = next((b["d"] for t, a, b in reversed(rows) if b and t <= 5.0), None)
# (seen, not judged: the barn fight's lycans each play a scripted part - I_CallFriends calls the others, WallBreak breaks
# its wall, the roof ones keep to their roofs - and, given to B's game with B its target, often keep to it there too, as
# they would in one player's game; 2026-12-01 bot B: target B, not lost, in its own action 1000/4952, 8.4 m off)
print("ONE: B's player %.1f m from it, %.1f m 5 s later (not judged: the fight's lycans play their parts)" % (d_start or -1, d_end or -1))
t2 = time.time()
print("TWO, A hits it: " + lua("A", "return B.hurt(%r, %f)" % (pick, mx * 0.02)))
rows2 = []
watch(2.5, rows2, t2)
back = next((t for t, a, b in rows2 if a and b and not a["copy"] and b["copy"]), None)
results.append(("TWO: A's hit takes it back, A's game runs it within 1.5 s (after %s s)" % ("never" if back is None else "%.2f" % back), back is not None and back <= 1.5))
# THREE: A's claim over, B's player 1.5 m from it
time.sleep(max(0.0, 6.3 - (time.time() - t2)))
sa = state("A")
if sa and not sa["dead"]:
    px, py, pz = sa["p"]
    # A's player 12 m further from it (A's game runs it, so it follows A a little), B's put 1.5 m from it
    pa = [float(x) for x in lua("A", "local p = B.player():call('get_Transform'):call('get_Position') return string.format('%.3f %.3f %.3f', p.x, p.y, p.z)").split()]
    vx, vz = pa[0] - px, pa[2] - pz
    n = max(0.1, (vx * vx + vz * vz) ** 0.5)
    print("A away from it: " + lua("A", "return tostring(B.warp(%f, %f, %f)):sub(1, 40)" % (pa[0] + vx / n * 12, pa[1], pa[2] + vz / n * 12)))
    print("B next to it: " + lua("B", "return tostring(B.warp(%f, %f, %f)):sub(1, 40)" % (px - vx / n * 1.5, py, pz - vz / n * 1.5)))
    t3 = time.time()
    rows3 = []
    watch(3.0, rows3, t3)
    a_d = lua("A", "local e = coop8_enemies.tracked[%r] if not e then return 'gone' end local me = B.player():call('get_Transform'):call('get_Position') local p = e.go:call('get_Transform'):call('get_Position') return string.format('%%.2f', math.sqrt((p.x-me.x)^2+(p.y-me.y)^2+(p.z-me.z)^2))" % pick)
    near = next((t for t, a, b in rows3 if a and b and not b["copy"] and a["copy"]), None)
    b_d = rows3[-1][2]["d"] if rows3 and rows3[-1][2] else -1
    if grabbed(rows3):
        print("THREE not judged: it held a player in a grab (not handed over then, by design)")
    elif a_d.replace(".", "").isdigit() and float(a_d) >= b_d + 3.0:
        results.append(("THREE: B's player 1.5 m from it (%.1f m), A's %s m: B's game runs it within 2.5 s (after %s s)" % (
            b_d, a_d, "never" if near is None else "%.2f" % near), near is not None and near <= 2.5))
    else:
        print("THREE not judged: A's player %s m from it, B's %.1f m (not 3 m apart)" % (a_d, b_d))
else:
    print("THREE not judged: the lycan is gone or dead")
print(lua("A", "return 'A as before (not fighting)'"))
print(lua("B", "if BOT_WALK then BOT_WALK.follow2 = true end return 'B as before (not fighting)'"))
for name, ok in results:
    print(("PASS " if ok else "FAIL ") + name)
print("TAG %d/%d" % (sum(1 for _, ok in results if ok), len(results)))
sys.exit(0 if all(ok for _, ok in results) else 1)
