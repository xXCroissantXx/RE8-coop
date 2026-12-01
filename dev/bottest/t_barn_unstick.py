"""t_barn_unstick.py (dev test, two bots, the barn fight save): our copy of a lycan the friend's game runs, left on a
roof while its lines put it on the ground below, is moved onto its line (bot B 2026-12-01: copies stayed on the barn's
second house roof 7-10 m from their lines for minutes; app.MoveController took our transform moves as a move of the
character controller, which the roof stopped: from ROOF toward GROUND it moved 0 - DesireDeltaPosition (0.80 -4.82
5.24), ActualDeltaPosition 0).
Load the barn fight first (load_slot.py A latest tps, load_slot.py B latest tps). The story is pushed to the attack;
B parks 24 m away, so A's game runs the lycans near A and B's follows them; none is provoked. One of them is held at
GROUND in A (its AI off for the test, put there with its MoveController.warp); once B's copy is there too, B's copy is
put on ROOF the same way.
B's copy is read just before drawing (PrepareRendering, after coop8_enemies placed it): its drawn place (transform) and
its character controller's (since 2026-12-01 a copy is placed there each frame, after the MoveController - the capsule
follows by its own sweeps, and the roof holds it: coop8_enemies_unstick warps it down).
PASS: within 2.0 s B's copy is drawn within 1.5 m of its line, and its capsule is within 1.5 m of it; both all through
the last 0.5 s of 2.5 s.

    python -I t_barn_unstick.py
"""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402
ROOF = (-38.71, -41.25, 169.42)
GROUND = (-37.96, -46.04, 174.61)


def lua(c, code, t=15):
    ok, r = v8bots.lua(c, code, t)
    return (str(r) if ok else "ERR " + str(r)).strip()


# both in the barn fight (a load once left a copy in Chapter1 at the barn's spot, with no lycans: 2026-12-01)
WHERE = "local n = 0 for id in pairs(coop8_enemies.tracked) do if id:find('c02_1_Barn_01/', 1, true) then n = n + 1 end end return tostring(B.state():find('/Chapter2/', 1, true) ~= nil) .. ' ' .. n"
for c in "AB":
    w = lua(c, WHERE).split()
    if len(w) != 2 or w[0] != "true" or int(w[1]) < 1:
        print("%s isn't in the barn fight (Chapter2, the barn's lycans out): %s - load it again (load_slot.py %s latest tps)" % (c, w, c))
        sys.exit(2)
# the same lycans out in both: a lycan one game finished before this load can stay finished there only (the enemy
# state kept across a load, SYNC_STATUS; the suite 2026-12-01: B killed WallBreak while fighting after a test, and
# after both loaded, B's WallBreak never came out while A's grabbed A) - not what this test is about
OUT = "local o = {} for id, e in pairs(coop8_enemies.tracked) do if not e.dead and id:find('c02_1_Barn_01/', 1, true) then o[#o + 1] = id:match('SpawnInfo_(.+)$') end end table.sort(o) return table.concat(o, ' ')"
out_a, out_b = lua("A", OUT), lua("B", OUT)
if out_a != out_b:
    print("SKIP the two games don't have the same lycans out after this load (A: %s | B: %s): the enemy state kept across a load, not this test" % (out_a, out_b))
    sys.exit(3)
print(lua("A", "B.god_on() coop8_enemies.friend_done = {} if BOT_WALK then BOT_WALK.follow2 = false end if BOT_FIGHT then BOT_FIGHT.on = false end return 'A ' .. B.state()"))
print(lua("B", "B.god_on() coop8_enemies.friend_done = {} if BOT_WALK then BOT_WALK.follow2 = false end if BOT_FIGHT then BOT_FIGHT.on = false end return 'B ' .. tostring(B.warp(-10.0, -45.2, 160.0))"))
print(lua("A", "local m = sdk.get_managed_singleton('app.LevelFlowManager') return 'push: ' .. tostring(pcall(m.call, m, 'sendNextNode', 'c02_1_BarnMain'))"))
# a lycan B follows (its line on the ground) that A's game runs; after a load the games settle who runs which within
# about 10-20 s (a fixed 8 s wait found none once, in the suite 2026-12-01)
pick, cands, t_wait = None, [], time.time()
while pick is None and time.time() - t_wait < 25:
    time.sleep(1.0)
    cands = lua("B", "local o = {} for id, pp in pairs(coop8_enemies.puppets) do if pp.s and pp.s[2] < -44 then o[#o + 1] = id end end return table.concat(o, ' ')").split()
    for cid in cands:
        if lua("A", "local e = coop8_enemies.tracked[%r] return tostring(e ~= nil and not e.dead and coop8_enemies.puppets[%r] == nil)" % (cid, cid)) == "true":
            pick = cid
            break
print("waited %.0f s for a lycan both ways" % (time.time() - t_wait))
rows = []
if not pick:
    print("no lycan both ways (B follows: %s)" % (cands or "none"))
    rows.append(("a lycan A's game runs and B's follows", False))
else:
    print("lycan: " + pick)
    WARP = """local e = coop8_enemies.tracked[%r]
local mc = e.go:call('getComponent(System.Type)', sdk.typeof('app.MoveController'))
return tostring(pcall(mc.call, mc, 'warp(via.vec3, via.Quaternion)', Vector3f.new(%f, %f, %f), e.go:call('get_Transform'):call('get_Rotation')))"""
    HOLD = "local e = coop8_enemies.tracked[%r] local th = e.up:call('get_think') return tostring(th and pcall(th.call, th, '%s(System.Object)', e.up))"
    print("A holds it still: " + lua("A", HOLD % (pick, "requestThinkOff")) + ", at the ground spot: " + lua("A", WARP % ((pick,) + GROUND)))
    OFF = "local pp = coop8_enemies.puppets[%r] local e = coop8_enemies.tracked[%r] if not (pp and e and pp.s) then return 'not followed' end local p = e.go:call('get_Transform'):call('get_Position') local s = pp.s return string.format('%%.2f m (here %%.2f %%.2f %%.2f, line %%.2f %%.2f %%.2f)', math.sqrt((p.x-s[1])^2+(p.y-s[2])^2+(p.z-s[3])^2), p.x, p.y, p.z, s[1], s[2], s[3])"
    time.sleep(2.0)
    print("B's copy before: " + lua("B", OFF % (pick, pick)))
    print("B's copy put on the roof: " + lua("B", WARP % ((pick,) + ROOF)))
    WATCH = """local id = %r
local ME = { t0 = os.clock(), back = nil, cback = nil, worst_end = 0, cworst_end = 0, first = nil }
TBU = ME
re.on_pre_application_entry('PrepareRendering', function()
  if TBU ~= ME or ME.result then return end
  if coop8_in_play and not coop8_in_play() then return end
  local t = os.clock() - ME.t0
  local ok, err = pcall(function()
    local pp, e = coop8_enemies.puppets[id], coop8_enemies.tracked[id]
    if not (pp and e and pp.s and e == pp.e) then ME.result = 'FAIL not followed any more' return end
    ME.mc = ME.mc or e.go:call('getComponent(System.Type)', sdk.typeof('app.MoveController'))
    local p = e.go:call('get_Transform'):call('get_Position')
    local c = ME.mc:get_field('<CharacterControllerPosition>k__BackingField')
    local s = pp.s
    local d = math.sqrt((p.x - s[1]) ^ 2 + (p.y - s[2]) ^ 2 + (p.z - s[3]) ^ 2)
    local dc = math.sqrt((c.x - s[1]) ^ 2 + (c.y - s[2]) ^ 2 + (c.z - s[3]) ^ 2)
    ME.first = ME.first or math.max(d, dc)
    if d <= 1.5 then ME.back = ME.back or t else ME.back = nil end
    if dc <= 1.5 then ME.cback = ME.cback or t else ME.cback = nil end
    if t > 2.0 then ME.worst_end = math.max(ME.worst_end, d) ME.cworst_end = math.max(ME.cworst_end, dc) end
  end)
  -- (a watcher never outlives its test: an enemy a load destroyed mustn't be touched)
  if not ok then ME.result = 'FAIL ' .. tostring(err) return end
  if t > 2.5 and not ME.result then
    ME.result = string.format('%%s %%.2f %%.2f %%d %%s %%.2f', tostring(ME.back), ME.worst_end, ME.first or -1, coop8_enemies.move.warps or 0,
      tostring(ME.cback), ME.cworst_end)
  end
end)
return 'watching'""" % pick
    print(lua("B", WATCH))
    time.sleep(3.2)
    res = lua("B", "return tostring(TBU and TBU.result)").split()
    print("B's copy after: " + lua("B", OFF % (pick, pick)))
    print("A lets it go: " + lua("A", HOLD % (pick, "requestThinkOn")))
    back = None if not res or res[0] in ("nil", "FAIL") else float(res[0])
    worst_end = float(res[1]) if len(res) > 1 and res[0] != "FAIL" else 99.0
    cback = None if len(res) < 6 or res[4] == "nil" else float(res[4])
    cworst_end = float(res[5]) if len(res) > 5 else 99.0
    print("first frame %s m off; drawn back within 1.5 m after %s s, its capsule after %s s; worst in the last 0.5 s %.2f m, capsule %.2f m; warps so far %s" % (
        res[2] if len(res) > 2 else "?", back, cback, worst_end, cworst_end, res[3] if len(res) > 3 else "?"))
    rows.append(("B's copy drawn on its line within 2.0 s", back is not None and back <= 2.0))
    rows.append(("its capsule there too within 2.0 s", cback is not None and cback <= 2.0))
    rows.append(("both still there in the last 0.5 s (worst %.2f m / capsule %.2f m, want <= 1.5)" % (worst_end, cworst_end), worst_end <= 1.5 and cworst_end <= 1.5))
print(lua("A", "return 'A as before (not fighting)'"))
print(lua("B", "if BOT_WALK then BOT_WALK.follow2 = true end return 'B as before (not fighting)'"))
for name, ok in rows:
    print(("PASS " if ok else "FAIL ") + name)
print("TBU %d/%d" % (sum(1 for _, ok in rows if ok), len(rows)))
sys.exit(0 if rows and all(ok for _, ok in rows) else 1)
