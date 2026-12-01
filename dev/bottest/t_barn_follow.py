"""t_barn_follow.py (dev test, two bots, the barn fight save): our copies of the lycans the friend's game runs follow
them through the fight, down off the barn's roofs and round its walls (bot B 2026-12-01: copies stayed on a roof
7-10 m from their lines for minutes; our transform moves were taken by app.MoveController as a move of the character
controller, which the roof stopped: DesireDeltaPosition (0.80 -4.82 5.24), ActualDeltaPosition 0), without warping
over and over.
Load the barn fight first (load_slot.py A latest tps, load_slot.py B latest tps). A (god mode, not fighting) stays in
the fight; the story is pushed to the attack, which brings the roof lycans out; B parks 24 m away, so A's game runs
the lycans near A and B's follows them; the lycans A's game runs are provoked (5 damage from A's player each, every
20 s). For WATCH s, just before drawing (PrepareRendering, after coop8_enemies placed its copies), B measures each
copy's drawn place (its transform) against its newest line (played back 0.15 s behind it since 2026-12-01: a lycan
would need to run 10 m/s for a second to reach 2 m), and its character controller's place against the drawn one (the
capsule follows by its own sweeps; one a roof or wall holds is warped after 0.4 s at 1.5 m).
Every 2 s each lycan's hip height is read in both games: the real one in A, our copy in B.
PASS: B followed at least 2 lycans; no copy was drawn more than 2 m from its line, nor its capsule more than 2 m from
it, for more than 1.0 s in a row; no copy was warped more than once every 2 s on average (a warp loop would be 2 a second);
on the same clip, at most 10% of the copies' hips more than 0.3 m off the real ones' (owner 2026-12-01: after a grab
the lycan "would slide some times tposing in the ground": copies held a roar's crouched last frame for good).

    python -I t_barn_follow.py [watch seconds]
"""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402
WATCH = float(sys.argv[1]) if len(sys.argv) > 1 else 60.0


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
# (the friend's "done" spawn points from earlier runs survive a load; cleared so this load's lycans stay out)
print(lua("A", "B.god_on() coop8_enemies.friend_done = {} if BOT_WALK then BOT_WALK.follow2 = false end if BOT_FIGHT then BOT_FIGHT.on = false end return 'A ' .. B.state()"))
print(lua("B", "B.god_on() coop8_enemies.friend_done = {} if BOT_WALK then BOT_WALK.follow2 = false end if BOT_FIGHT then BOT_FIGHT.on = false end return 'B ' .. tostring(B.warp(-10.0, -45.2, 160.0))"))
print(lua("A", "local m = sdk.get_managed_singleton('app.LevelFlowManager') return 'push: ' .. tostring(pcall(m.call, m, 'sendNextNode', 'c02_1_BarnMain'))"))
time.sleep(8)
PROVOKE = """local me = B.player():call('get_Transform'):call('get_Position')
local n = 0
for id, e in pairs(coop8_enemies.tracked) do
  local ok, p = pcall(function() return e.go:call('get_Transform'):call('get_Position') end)
  if ok and p and p.y > -90 and not e.dead and not coop8_enemies.puppets[id] then
    local d = math.sqrt((p.x-me.x)^2+(p.y-me.y)^2+(p.z-me.z)^2)
    if d < 30 and pcall(B.hurt, id, 5) then n = n + 1 end
  end
end
return 'provoked ' .. n"""
WATCHER = """local ME = { t0 = os.clock(), followed = {}, worst = {}, run = {}, maxd = {}, warps0 = {}, warps = {}, mc = {}, crun = {}, cworst = {} }
TBF = ME
re.on_pre_application_entry('PrepareRendering', function()
  if TBF ~= ME or ME.done then return end
  if coop8_in_play and not coop8_in_play() then return end
  local now = os.clock()
  -- (a watcher never outlives its test: an enemy a load destroyed mustn't be touched)
  if now - ME.t0 > WATCH_CAP then ME.done = true return end
  for id, pp in pairs(coop8_enemies.puppets) do
    local e = coop8_enemies.tracked[id]
    if e and e == pp.e and pp.s and now - pp.recv < 0.5 then          -- (confirmed by coop8_enemies this frame)
      local ok, p, c = pcall(function()
        ME.mc[id] = ME.mc[id] or e.go:call('getComponent(System.Type)', sdk.typeof('app.MoveController'))
        return e.go:call('get_Transform'):call('get_Position'), ME.mc[id]:get_field('<CharacterControllerPosition>k__BackingField')
      end)
      if ok and p and c then
        local s = pp.s
        local d = math.sqrt((p.x - s[1]) ^ 2 + (p.y - s[2]) ^ 2 + (p.z - s[3]) ^ 2)
        local dc = math.sqrt((p.x - c.x) ^ 2 + (p.y - c.y) ^ 2 + (p.z - c.z) ^ 2)
        ME.followed[id] = true
        ME.maxd[id] = math.max(ME.maxd[id] or 0, d)
        if d > 2.0 then ME.run[id] = ME.run[id] or now else ME.run[id] = nil end
        if ME.run[id] then ME.worst[id] = math.max(ME.worst[id] or 0, now - ME.run[id]) end
        if dc > 2.0 then ME.crun[id] = ME.crun[id] or now else ME.crun[id] = nil end
        if ME.crun[id] then ME.cworst[id] = math.max(ME.cworst[id] or 0, now - ME.crun[id]) end
        ME.warps0[id] = ME.warps0[id] or (pp.warps or 0)
        ME.warps[id] = (pp.warps or 0) - ME.warps0[id]
      end
    end
  end
end)
return 'watching'"""
REPORT = """local ME = TBF
ME.done = true
local rows, n, worst, most = {}, 0, 0, 0
for id in pairs(ME.followed) do
  n = n + 1
  worst = math.max(worst, ME.worst[id] or 0, ME.cworst[id] or 0)
  most = math.max(most, ME.warps[id] or 0)
  rows[#rows + 1] = string.format('%s: at most %.1f m off, %.2f s in a row over 2 m (capsule %.2f s), %d warps', id:match('SpawnInfo_(.+)$') or id,
    ME.maxd[id] or 0, ME.worst[id] or 0, ME.cworst[id] or 0, ME.warps[id] or 0)
end
table.sort(rows)
return n .. ' ' .. string.format('%.2f', worst) .. ' ' .. most .. '\\n' .. table.concat(rows, '\\n')"""
# Each lycan's hip height, the real one in A and our copy in B, on the same clip (2026-12-01: copies held a roar's
# crouched last frame on layer 3 for good and drew 0.9 m low - "the lycan would slide some times tposing in the ground")
HIPS = r"""
local o = {}
for id, e in pairs(coop8_enemies.tracked) do
  local ok, s = pcall(function()
    local tr = e.go:call('get_Transform')
    if tr:call('get_Position').y < -90 or e.dead then return nil end
    local l0 = e.go:call('getComponent(System.Type)', sdk.typeof('via.motion.Motion')):call('getLayer', 0)
    local h = tr:call('getJointByName', 'Hip')
    return string.format('%s|%s/%s|%.2f|%s', id, tostring(l0:call('get_MotionBankID')), tostring(l0:call('get_MotionID')),
      h and h:call('get_LocalPosition').y or -9, coop8_enemies.puppets[id] and 'P' or 'R')
  end)
  if ok and s then o[#o + 1] = s end
end
return table.concat(o, ';')
"""
hip_n, hip_bad, hip_eg = 0, 0, []
print(lua("B", "local WATCH_CAP = %.0f\n" % (WATCH + 20) + WATCHER))
t0 = time.time()
prov_t = 0
while time.time() - t0 < WATCH:
    if time.time() - prov_t > 20:
        prov_t = time.time()
        print("%.0f s A: %s" % (time.time() - t0, lua("A", PROVOKE)))
    ha = {x.split("|")[0]: x.split("|") for x in lua("A", HIPS).split(";") if x.count("|") == 3}
    hb = {x.split("|")[0]: x.split("|") for x in lua("B", HIPS).split(";") if x.count("|") == 3}
    for k, rb in hb.items():
        ra = ha.get(k)
        if ra and ra[3] == "R" and rb[3] == "P" and ra[1] == rb[1]:            # A runs it, B follows, same clip
            hip_n += 1
            if abs(float(ra[2]) - float(rb[2])) > 0.3:
                hip_bad += 1
                if len(hip_eg) < 4:
                    hip_eg.append("%s %s: A %s, B %s" % (k.split("SpawnInfo_")[-1], ra[1], ra[2], rb[2]))
    time.sleep(2)
rep = lua("B", REPORT).split("\n")
head = rep[0].split()
ok_head = len(head) >= 3 and head[0].isdigit()
n, worst, most = (int(head[0]), float(head[1]), int(head[2])) if ok_head else (0, 99.0, 999)
print("B's copies:")
for r in rep[1:]:
    print("   " + r)
print(lua("A", "return 'A as before (not fighting)'"))
print(lua("B", "if BOT_WALK then BOT_WALK.follow2 = true end return 'B as before (not fighting)'"))
max_warps = int(WATCH / 2)
hip_share = hip_bad / hip_n if hip_n else 1.0
print("hips off by more than 0.3 m: %d of %d (%s)" % (hip_bad, hip_n, "; ".join(hip_eg) or "none"))
rows = [("B followed at least 2 of the lycans A's game runs", n >= 2),
        ("no copy drawn over 2 m from its line, nor its capsule over 2 m from it, for more than 1.0 s in a row (worst %.2f s)" % worst, worst <= 1.0),
        ("no copy warped more than once every 2 s (most %d in %.0f s, want <= %d)" % (most, WATCH, max_warps), most <= max_warps),
        ("copies' hips at the real ones' height on the same clip (%.0f%% of %d samples over 0.3 m off, want <= 10%%)" % (hip_share * 100, hip_n),
         hip_n >= 5 and hip_share <= 0.1)]
for name, ok in rows:
    print(("PASS " if ok else "FAIL ") + name)
print("TBF %d/%d" % (sum(1 for _, ok in rows if ok), len(rows)))
sys.exit(0 if all(ok for _, ok in rows) else 1)
