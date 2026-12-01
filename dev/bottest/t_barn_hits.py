"""t_barn_hits.py (dev test, two bots, the barn fight save): lycans the friend's game runs react and die alike on both
screens (owner 2026-12-01: "fully refine the enemies including their sync, animations, and targeting make it feel like
a full actual co op experience"). Bot B before: a copy our player killed stood frozen on its last clip (hip 1.02 m above
its feet) while the real one lay down in the friend's game (0.27 m) - the copy died with its AI off, and the game's
death never started on it.
Load the barn fight first (load_slot.py A latest tps, load_slot.py B latest tps). The story is pushed to the attack;
B parks 24 m away, so A's game runs the lycans and B's follows them. Two lycans B follows are picked; both games record
their layer 0 clip (A: the real ones, A's clock; B: our copies, A's clock as B knows it), hip height and place, every
frame. ONE: A's player hits it for 15% of its health (since 2026-12-01 a hit hands a lycan to the hitter's game, so the
runner's player hits it here: its reaction is the runner's, shown on our copy), then 4 s later B's player hits it for
twice its health (a killing hit hands nothing over). TWO: A's player kills it.
THREE: A's player hits it, and 0.3 s later - while B still guards against echoing A's damage - B's player kills it.
FOUR: B's player hits it, and 0.3 s later A's player kills it (review 2026-12-01: a kill inside that guard wasn't sent,
and the other game's lycan lived on - running and attacking while dead in one game, or standing up after its death).
PASS: the hit reaches our copy (its health within 1% of A's within 1.0 s); the clips A's lycan played in the 2 s after
the hit show on our copy, each within 0.5 s of A's (A's clock); the kill reaches A (dead there within 1.0 s); for each
kill, the clips the real one played in the 3 s after its death (its death) show on our copy within 0.5 s, and 3 s after
(or just before the game takes the body away, a lycan's after about 2 s) both are down (hip under 0.6 m above the feet)
within 2 m of each other; within 12 s our copies are given back to our game with their MoveControllers as they were
(RootPositionScale back from 0), or their bodies taken away; THREE dead in A, and FOUR dead in B, within 1.5 s.

    python -I t_barn_hits.py
"""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402
REC_S = 24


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
picks, t_wait = [], time.time()
while len(picks) < 4 and time.time() - t_wait < 40:
    time.sleep(1.0)
    cands = lua("B", "local o = {} for id, pp in pairs(coop8_enemies.puppets) do if pp.s and pp.root and not pp.ep_buf then o[#o + 1] = id end end return table.concat(o, ' ')").split()
    picks = [cid for cid in cands
             if lua("A", "local e = coop8_enemies.tracked[%r] return tostring(e ~= nil and not e.dead and coop8_enemies.puppets[%r] == nil)" % (cid, cid)) == "true"][:4]
print("waited %.0f s for four lycans both ways" % (time.time() - t_wait))
if len(picks) < 4:
    # (not this test's matter: after a load the games settle who runs which, and a lycan holding A in a grab doesn't count)
    print("SKIP only %d lycans A's game runs and B's follows, not held, within 40 s (%s) - load again" % (len(picks), picks))
    sys.exit(3)
ONE, TWO, THREE, FOUR = picks
print("ONE (our player hits and kills it): " + ONE)
print("TWO (A's player kills it): " + TWO)
print("THREE (A's player hits it, ours kills it 0.3 s later): " + THREE)
print("FOUR (our player hits it, A's kills it 0.3 s later): " + FOUR)
REC = """local ids, COPY, SECS = { %r, %r, %r, %r }, %s, %d
local ME = { t0 = os.clock(), rows = {} }
THR = ME
local hips = {}
re.on_frame(function()
  if THR ~= ME or ME.done then return end
  local now = os.clock()
  if now - ME.t0 > SECS then ME.done = true return end
  for k, id in ipairs(ids) do
    local e = coop8_enemies.tracked[id]
    if e then pcall(function()
      local mo = e.go:call('getComponent(System.Type)', sdk.typeof('via.motion.Motion'))
      local l0 = mo:call('getLayer', 0)
      local tr = e.go:call('get_Transform')
      hips[id] = hips[id] or tr:call('getJointByName', 'Hip')
      local p, h = tr:call('get_Position'), hips[id]:call('get_Position')
      local fn = COPY and coop8_ghost_friend_clock and coop8_ghost_friend_clock(now) or now
      local pp = coop8_enemies.puppets[id]
      local mc = e.go:call('getComponent(System.Type)', sdk.typeof('app.MoveController'))
      ME.rows[#ME.rows + 1] = string.format('%%d|%%.4f|%%.4f|%%d/%%d|%%.2f|%%.2f %%.2f %%.2f|%%s|%%s|%%s|%%.1f', k, now, fn, l0:call('get_MotionBankID'), l0:call('get_MotionID'),
        h.y - p.y, p.x, p.y, p.z, tostring(e.dc:call('get_isDead')), tostring(pp ~= nil and pp.e == e), tostring(mc:get_field('RootPositionScale')), e.dc:call('get_health'))
    end) end
  end
end)
return 'recording'"""
print(lua("A", REC % (ONE, TWO, THREE, FOUR, "false", REC_S)))
print(lua("B", REC % (ONE, TWO, THREE, FOUR, "true", REC_S)))
FN = "return string.format('%.4f', coop8_ghost_friend_clock(os.clock()))"
mx = float(lua("B", "return tostring(coop8_enemies.tracked[%r].dc:call('get_maxHealth'))" % ONE))
time.sleep(1.5)
t_hit = float(lua("B", FN))
print("A hits ONE (%.0f): %s" % (mx * 0.15, lua("A", "return B.hurt(%r, %f)" % (ONE, mx * 0.15))))
time.sleep(4.0)
t_kill1 = float(lua("B", FN))
print("B kills ONE: " + lua("B", "return B.hurt(%r, %f)" % (ONE, mx * 2)))
time.sleep(1.0)
t_kill2 = float(lua("B", FN))
print("A kills TWO: " + lua("A", "return B.hurt(%r, %f)" % (TWO, 100000)))
time.sleep(1.5)
print("A hits THREE: " + lua("A", "return B.hurt(%r, %f)" % (THREE, mx * 0.1)))
time.sleep(0.3)
t_kill3 = float(lua("B", FN))
print("B kills THREE: " + lua("B", "return B.hurt(%r, %f)" % (THREE, mx * 2)))
time.sleep(1.5)
print("B hits FOUR: " + lua("B", "return B.hurt(%r, %f)" % (FOUR, mx * 0.1)))
time.sleep(0.3)
t_kill4 = float(lua("B", FN))
print("A kills FOUR: " + lua("A", "return B.hurt(%r, %f)" % (FOUR, 100000)))
time.sleep(REC_S - 10.1 + 1.0)
data = {}
for c in "AB":
    rows, i = [], 1
    while True:
        r = lua(c, "local t = {} for k = %d, math.min(%d, #THR.rows) do t[#t + 1] = THR.rows[k] end return #THR.rows .. '#' .. table.concat(t, ';')" % (i, i + 1499), 30)
        total, _, body = r.partition("#")
        if body: rows.extend(body.split(";"))
        i += 1500
        if not total.isdigit() or i > int(total): break
    data[c] = {1: [], 2: [], 3: [], 4: []}
    for l in rows:
        f = l.split("|")
        if len(f) != 10: continue
        data[c][int(f[0])].append(dict(t=float(f[1]), fn=float(f[2]), clip=f[3], hip=float(f[4]), p=tuple(float(x) for x in f[5].split()), dead=f[6] == "true",
                                       copy=f[7] == "true", rps=f[8], hp=float(f[9])))
    print(c, len(rows), "rows")
rows = []


def clips_follow(a, b, t0, secs, what):
    # the clips the real one played from t0 for secs show on our copy within 0.5 s (A's clock)
    seq = []
    for r in a:
        if t0 <= r["t"] <= t0 + secs and (not seq or seq[-1][1] != r["clip"]):
            seq.append((r["t"], r["clip"]))
    late = []
    for ta, clip in seq:
        seen = next((r["fn"] for r in b if r["fn"] >= ta - 0.05 and r["clip"] == clip), None)
        if seen is None or seen - ta > 0.5:
            late.append("%s (A at +%.2f, ours %s)" % (clip, ta - t0, "never" if seen is None else "%.2f s late" % (seen - ta)))
    rows.append(("%s: A's clips on our copy within 0.5 s (%d: %s; late: %s)" % (what, len(seq), " ".join(c for _, c in seq), "; ".join(late) or "none"),
                 len(seq) >= 1 and not late))


def down_together(a, b, t_dead_a, what):
    # 3 s after its death, or just before the game takes the body away (a lycan's after about 2 s: its death clip's own
    # events) in either game - at least 1.0 s into the death
    t_end = min([t_dead_a + 3.0] + [x[-1]["t"] - 0.1 for x in (a,) if x] + [x[-1]["fn"] - 0.1 for x in (b,) if x])
    a_end = next((r for r in a if r["t"] >= t_end), None)
    b_end = next((r for r in b if r["fn"] >= t_end), None)
    if a_end and b_end and t_end >= t_dead_a + 1.0:
        dd = sum((x - y) ** 2 for x, y in zip(a_end["p"], b_end["p"])) ** 0.5
        rows.append(("%s: %.1f s into its death, both down (hip %.2f / %.2f m above the feet, want < 0.6) within 2 m (%.2f m)" % (
            what, t_end - t_dead_a, a_end["hip"], b_end["hip"], dd), a_end["hip"] < 0.6 and b_end["hip"] < 0.6 and dd <= 2.0))
    else:
        rows.append(("%s: both down (rows to %.1f s into its death; want 1.0+)" % (what, t_end - t_dead_a), False))


A1, B1, A2, B2 = data["A"][1], data["B"][1], data["A"][2], data["B"][2]
a_hp = next((r["hp"] for r in A1 if r["t"] > t_hit + 0.2), None)
b_hp = next((r["hp"] for r in B1 if r["fn"] > t_hit + 1.0), None)
rows.append(("ONE: the hit reaches our copy (A %s, B %s 1 s later)" % (a_hp, b_hp), b_hp is not None and a_hp is not None and abs(a_hp - b_hp) <= mx * 0.01))
clips_follow(A1, B1, t_hit, 2.0, "ONE hit")
a_dead1 = next((r["t"] for r in A1 if r["dead"] and r["t"] >= t_kill1), None)
rows.append(("ONE: the kill reaches A (dead there %s s after)" % ("never" if a_dead1 is None else "%.2f" % (a_dead1 - t_kill1)), a_dead1 is not None and a_dead1 - t_kill1 <= 1.0))
if a_dead1 is not None:
    clips_follow(A1, B1, a_dead1, 3.0, "ONE death")
    down_together(A1, B1, a_dead1, "ONE")
a_dead2 = next((r["t"] for r in A2 if r["dead"] and r["t"] >= t_kill2), None)
rows.append(("TWO: A's kill lands there (dead %s s after)" % ("never" if a_dead2 is None else "%.2f" % (a_dead2 - t_kill2)), a_dead2 is not None))
if a_dead2 is not None:
    clips_follow(A2, B2, a_dead2, 3.0, "TWO death")
    down_together(A2, B2, a_dead2, "TWO")
A3, B3, A4, B4 = data["A"][3], data["B"][3], data["A"][4], data["B"][4]
a_dead3 = next((r["t"] for r in A3 if r["dead"] and r["t"] >= t_kill3), None)
rows.append(("THREE: our kill inside the guard reaches A (dead there %s s after)" % ("never" if a_dead3 is None else "%.2f" % (a_dead3 - t_kill3)),
             a_dead3 is not None and a_dead3 - t_kill3 <= 1.5))
b_dead4 = next((r["fn"] for r in B4 if r["dead"] and r["fn"] >= t_kill4), None)
rows.append(("FOUR: A's kill inside its guard reaches our copy (dead here %s s after)" % ("never" if b_dead4 is None else "%.2f" % (b_dead4 - t_kill4)),
             b_dead4 is not None and b_dead4 - t_kill4 <= 1.5))
# given back to our game's AI (its MoveController as it was), or its body taken away by the game (coop8_enemies drops
# it, putting its MoveController back too - t_puppet_root_restore checks that path's writes)
for name, b, tk in (("ONE", B1, t_kill1), ("TWO", B2, t_kill2)):
    back = next((r for r in b if r["fn"] >= tk and not r["copy"]), None)
    gone = b and b[-1]["fn"] < b[0]["fn"] + REC_S - 1.0 and b[-1]["copy"]
    rps = back["rps"] if back else (b[-1]["rps"] if b else "?")
    how = ("given back after %.1f s, RootPositionScale %s" % (back["fn"] - tk, rps)) if back else (
        "its body taken away %.1f s after" % (b[-1]["fn"] - tk) if gone else "still a copy at the end")
    rows.append(("%s: given back or taken away within 12 s (%s)" % (name, how),
                 (back is not None and back["fn"] - tk <= 12.0 and rps not in ("0.0", "0")) or (back is None and gone and b[-1]["fn"] - tk <= 12.0)))
print(lua("A", "return 'A as before (not fighting)'"))
print(lua("B", "if BOT_WALK then BOT_WALK.follow2 = true end return 'B as before (not fighting)'"))
for name, ok in rows:
    print(("PASS " if ok else "FAIL ") + name)
print("THI %d/%d" % (sum(1 for _, ok in rows if ok), len(rows)))
sys.exit(0 if all(ok for _, ok in rows) else 1)
