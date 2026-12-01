"""t_barn_smooth.py (dev test, two bots, the barn fight save): our copies of the lycans the friend's game runs move
and look like the real ones (owner 2026-12-01: "the lycans seem to have a little bit of rubberbanding and then also
sometimes their jaw gets stretched back"). Bot B before: a copy's speed went from 0.2 to 2.5 times the real one's,
frame to frame (it closed on each new line, 15 a second, then slowed), its own clip carried it on and we pulled it
back (0.5, 0.35, 0.22 m back on three frames); its jaw 14-25 degrees off the real one's (the roar layer is additive on
the real one, BlendMode 1, and was played as an override).
Load the barn fight first (load_slot.py A latest tps, load_slot.py B latest tps). As in t_barn_follow.py: A in the
fight (god mode, not fighting), the story pushed to the attack, B parked 24 m away, A's lycans provoked every 10 s.
For SECS s, every frame: in B each copy's drawn place just before drawing (PrepareRendering: its transform - the hip
follows it within 5-8 cm; its character controller's place, read before, was 11-15 cm off it) and its jaw at the end
of the frame (after the joint expressions, which come after PrepareRendering and move the jaw), with A's clock (B's
coop8_ghost_friend_clock); in A each real lycan's place and jaw at the end of the frame, with its clock.
PASS, over the copies (a copy needs 100+ moving frames to count):
  - backward steps (2 cm or more against the real one's motion) in at most 2% of moving frames
  - speed, our copy's per frame over the real one's (over 0.1 s around it): 10th percentile >= 0.6, 90th <= 1.6
  - jaw: the angle to the real one's (at our copy's lag) median <= 5 degrees, 90th percentile <= 12
  - jumps (0.5 m or more in a frame, the real one moving under 0.25 m in it): at most 1 per copy (bot B before: a
    copy put 1.3 m ahead and gliding back)

    python -I t_barn_smooth.py [seconds]
"""
import collections, bisect, math, os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402
SECS = float(sys.argv[1]) if len(sys.argv) > 1 else 30


def lua(c, code, t=20):
    ok, r = v8bots.lua(c, code, t)
    return (str(r) if ok else "ERR " + str(r)).strip()


# both in the barn fight with the same lycans out (see t_barn_follow.py)
WHERE = "local n = 0 for id in pairs(coop8_enemies.tracked) do if id:find('c02_1_Barn_01/', 1, true) then n = n + 1 end end return tostring(B.state():find('/Chapter2/', 1, true) ~= nil) .. ' ' .. n"
for c in "AB":
    w = lua(c, WHERE).split()
    if len(w) != 2 or w[0] != "true" or int(w[1]) < 1:
        print("%s isn't in the barn fight (Chapter2, the barn's lycans out): %s - load it again (load_slot.py %s latest tps)" % (c, w, c))
        sys.exit(2)
OUT_L = "local o = {} for id, e in pairs(coop8_enemies.tracked) do if not e.dead and id:find('c02_1_Barn_01/', 1, true) then o[#o + 1] = id:match('SpawnInfo_(.+)$') end end table.sort(o) return table.concat(o, ' ')"
out_a, out_b = lua("A", OUT_L), lua("B", OUT_L)
if out_a != out_b:
    print("SKIP the two games don't have the same lycans out after this load (A: %s | B: %s): the enemy state kept across a load, not this test" % (out_a, out_b))
    sys.exit(3)
DATA, FIG = {}, []
REC_B = r"""
local ME = { t0 = os.clock(), rows = {}, n = 0 }
RUB = ME
re.on_pre_application_entry('PrepareRendering', function()
  if RUB ~= ME or ME.done then return end
  if coop8_in_play and not coop8_in_play() then return end
  local stm = sdk.get_managed_singleton('app.SceneTransitionManager')
  if stm and stm:call('get_isRunningTransition') == true then return end
  local now = os.clock()
  if now - ME.t0 > SECS + 2 then ME.done = true return end
  local fn = coop8_ghost_friend_clock and coop8_ghost_friend_clock(now) or -1
  for id, pp in pairs(coop8_enemies.puppets) do
    local e = coop8_enemies.tracked[id]
    if e and e == pp.e and pp.s then
      pcall(function()
        local tr = e.go:call('get_Transform')
        local p = tr:call('get_Position')
        local j = tr:call('getJointByName', 'FACIAL_C_Jaw')
        local q = j and j:call('get_LocalRotation')
        local s = pp.s
        ME.n = ME.n + 1
        if ME.n < 30000 then
          ME.rows[#ME.rows + 1] = string.format('%s|%.4f|%.4f|%.3f|%.3f|%.3f|%.3f|%.3f|%.3f|%.3f|%.3f|%.3f|%.2f|%d|%.3f,%.3f,%.3f,%.3f|%s/%s',
            id:match('SpawnInfo_(.+)$'), now, fn, p.x, p.y, p.z, pp.wx or p.x, pp.wy or p.y, pp.wz or p.z, s[1], s[2], s[3], now - pp.recv, pp.warps or 0,
            q and q.x or 0, q and q.y or 0, q and q.z or 0, q and q.w or 0, tostring(math.floor(s[8])), tostring(math.floor(s[9])))
        end
      end)
    end
  end
end)
re.on_frame(function()
  if RUB ~= ME or ME.done then return end
  local now = os.clock()
  local fn = coop8_ghost_friend_clock and coop8_ghost_friend_clock(now) or -1
  for id, pp in pairs(coop8_enemies.puppets) do
    local e = coop8_enemies.tracked[id]
    if e and e == pp.e then
      pcall(function()
        local j = e.go:call('get_Transform'):call('getJointByName', 'FACIAL_C_Jaw')
        local q = j and j:call('get_LocalRotation')
        if q and #ME.rows < 60000 then
          ME.rows[#ME.rows + 1] = string.format('J|%s|%.4f|%.4f|%.3f,%.3f,%.3f,%.3f', id:match('SpawnInfo_(.+)$'), now, fn, q.x, q.y, q.z, q.w)
        end
      end)
    end
  end
end)
return 'recording B'
"""
REC_A = r"""
local ME = { t0 = os.clock(), rows = {} }
RUA = ME
re.on_frame(function()
  if RUA ~= ME or ME.done then return end
  local now = os.clock()
  if now - ME.t0 > SECS + 2 then ME.done = true return end
  for id, e in pairs(coop8_enemies.tracked) do
    if not coop8_enemies.puppets[id] and not e.dead then
      pcall(function()
        local tr = e.go:call('get_Transform')
        local p = tr:call('get_Position')
        if p.y < -90 then return end
        local j = tr:call('getJointByName', 'FACIAL_C_Jaw')
        local q = j and j:call('get_LocalRotation')
        if #ME.rows < 30000 then
          ME.rows[#ME.rows + 1] = string.format('%s|%.4f|%.3f|%.3f|%.3f|%.3f,%.3f,%.3f,%.3f', id:match('SpawnInfo_(.+)$'), now, p.x, p.y, p.z,
            q and q.x or 0, q and q.y or 0, q and q.z or 0, q and q.w or 0)
        end
      end)
    end
  end
end)
return 'recording A'
"""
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
print(lua("A", "B.god_on() coop8_enemies.friend_done = {} if BOT_WALK then BOT_WALK.follow2 = false end if BOT_FIGHT then BOT_FIGHT.on = false end return 'A ready'"))
print(lua("B", "B.god_on() coop8_enemies.friend_done = {} if BOT_WALK then BOT_WALK.follow2 = false end if BOT_FIGHT then BOT_FIGHT.on = false end return tostring(B.warp(-10.0, -45.2, 160.0)):sub(1, 30)"))
print(lua("A", "local m = sdk.get_managed_singleton('app.LevelFlowManager') return 'push: ' .. tostring(pcall(m.call, m, 'sendNextNode', 'c02_1_BarnMain'))"))
time.sleep(8)
print(lua("A", PROVOKE))
print(lua("A", ("local SECS = %f\n" % SECS) + REC_A))
print(lua("B", ("local SECS = %f\n" % SECS) + REC_B))
t0 = time.time()
while time.time() - t0 < SECS:
    time.sleep(10)
    print(lua("A", PROVOKE))
time.sleep(2.5)
for c, g in (("B", "RUB"), ("A", "RUA")):
    chunks, i = [], 1
    while True:
        r = lua(c, "local t = {} for k = %d, math.min(%d, #%s.rows) do t[#t + 1] = %s.rows[k] end return #%s.rows .. '#' .. table.concat(t, ';')" % (i, i + 1999, g, g, g), 30)
        total, _, body = r.partition("#")
        if body:
            chunks.extend(body.split(";"))
        i += 2000
        if not total.isdigit() or i > int(total):
            break
    DATA[c] = chunks
    print(c, len(chunks), "rows")
    if os.environ.get("TBS_DUMP"):                     # (the raw rows, to look into a failure)
        with open(os.path.join(os.environ["TBS_DUMP"], c + ".txt"), "w") as fh:
            fh.write(chr(10).join(chunks))

B, BJ = collections.defaultdict(list), collections.defaultdict(list)
for l in DATA["B"]:
    f = l.split("|")
    if f[0] == "J" and len(f) == 5:
        BJ[f[1]].append(dict(t=float(f[2]), fn=float(f[3]), jaw=[float(x) for x in f[4].split(",")]))
        continue
    if len(f) < 16: continue
    B[f[0]].append(dict(t=float(f[1]), fn=float(f[2]), p=(float(f[3]), float(f[4]), float(f[5])), ad=(float(f[6]), float(f[7]), float(f[8])),
                         s=(float(f[9]), float(f[10]), float(f[11])), age=float(f[12]), warps=int(f[13]), jaw=[float(x) for x in f[14].split(",")], clip=f[15]))
A = collections.defaultdict(list)
for l in DATA["A"]:
    f = l.split("|")
    if len(f) < 6: continue
    A[f[0]].append(dict(t=float(f[1]), p=(float(f[2]), float(f[3]), float(f[4])), jaw=[float(x) for x in f[5].split(",")]))
def sub(a, b): return tuple(x - y for x, y in zip(a, b))
def norm(a): return math.sqrt(sum(x * x for x in a))
def dot(a, b): return sum(x * y for x, y in zip(a, b))
def a_at(arr, ts, t):
    i = bisect.bisect_left(ts, t)
    if i <= 0: return arr[0]
    if i >= len(arr): return arr[-1]
    return arr[i] if abs(arr[i]["t"] - t) < abs(arr[i - 1]["t"] - t) else arr[i - 1]
def a_pos(arr, ts, t):
    # the real one's place at t, blended between A's two frames around it (its nearest frame alone stepped the
    # reference: two of our frames on one of A's read as standing still, the next as a double step)
    i = bisect.bisect_left(ts, t)
    if i <= 0: return arr[0]["p"]
    if i >= len(arr): return arr[-1]["p"]
    a, b = arr[i - 1], arr[i]
    k = (t - a["t"]) / ((b["t"] - a["t"]) or 1)
    return tuple(x + (y - x) * k for x, y in zip(a["p"], b["p"]))
def qang(a, b):
    if not any(a) or not any(b): return None
    d = abs(dot(a, b)) / (norm(a) * norm(b))
    return math.degrees(2 * math.acos(min(1.0, d)))
for k in sorted(B):
    rows = B[k]
    if k not in A or len(rows) < 60: continue
    ar = A[k]; ats = [r["t"] for r in ar]
    best = None
    for L in [x * 0.02 for x in range(0, 21)]:
        errs = [norm(sub(r["p"], a_pos(ar, ats, r["fn"] - L))) for r in rows if r["fn"] > 0]
        rms = math.sqrt(sum(e * e for e in errs) / len(errs))
        if not best or rms < best[1]: best = (L, rms, sorted(errs))
    L, rms, errs = best
    back, moving, pulses, back_eg, jumps, jump_eg = 0, 0, [], [], 0, []
    for i in range(1, len(rows)):
        r0, r1 = rows[i - 1], rows[i]
        dt = r1["t"] - r0["t"]
        if dt <= 0 or dt > 0.1: continue
        step = sub(r1["p"], r0["p"])
        # the real one's velocity over 0.1 s around this frame (frame to frame it can shake on the spot in its own
        # game: A's WallBreak against its wall, 1-7 cm back and forth each frame, 0.3 m/s over 0.1 s); our copy's own
        # step, frame to frame (its pulsing is what this looks for)
        vel = tuple((x - y) / 0.1 for x, y in zip(a_pos(ar, ats, r1["fn"] - L + 0.05), a_pos(ar, ats, r1["fn"] - L - 0.05)))
        va = tuple(x * dt for x in vel)
        sa = norm(vel)
        if norm(step) >= 0.5 and norm(va) < 0.25:
            jumps += 1
            if len(jump_eg) < 3: jump_eg.append("jump %.2f m at t%.2f (real one %.2f m; drawn %.2f m off where we put it, which moved %.2f m; warps %d, line age %.2f, clip %s)" % (
                norm(step), r1["t"] - rows[0]["t"], norm(va), norm(sub(r1["p"], r1["ad"])), norm(sub(r1["ad"], r0["ad"])), r1["warps"], r1["age"], r1["clip"]))
        if sa > 1.0:
            moving += 1
            along = dot(step, va) / (norm(va) or 1)
            if along < -0.02:
                back += 1
                if len(back_eg) < 3: back_eg.append("%.3f m back at t%.2f (ad %.3f, line age %.2f, clip %s)" % (-along, r1["t"] - rows[0]["t"], norm(r1["ad"]), r1["age"], r1["clip"]))
            pulses.append(norm(step) / dt / sa)
    jaws = []
    for r in BJ.get(k, []):
        if r["fn"] <= 0: continue
        a = a_at(ar, ats, r["fn"] - L)
        g = qang(r["jaw"], a["jaw"])
        if g is not None: jaws.append((g, "-", r["t"] - rows[0]["t"]))
    jaws.sort(reverse=True)
    sp = sorted(pulses)
    FIG.append(dict(k=k, moving=moving, back=back, jumps=jumps, p10=sp[int(len(sp) * 0.1)] if sp else None, p90=sp[int(len(sp) * 0.9)] if sp else None,
                    jaw_med=sorted(g for g, _, _ in jaws)[len(jaws) // 2] if jaws else None, jaw_p90=sorted(g for g, _, _ in jaws)[int(len(jaws) * 0.9)] if jaws else None))
    print("%-21s %4d fr | lag %.2f s, off med %.2f p90 %.2f max %.2f m | moving %d, back steps %d | speed ratio p10 %.2f p50 %.2f p90 %.2f | warps %d" % (
        k, len(rows), L, errs[len(errs) // 2], errs[int(len(errs) * 0.9)], errs[-1], moving, back,
        sp[int(len(sp) * 0.1)] if sp else -1, sp[len(sp) // 2] if sp else -1, sp[int(len(sp) * 0.9)] if sp else -1, rows[-1]["warps"] - rows[0]["warps"]))
    for eg in back_eg + jump_eg: print("     " + eg)
    if jaws:
        js = sorted(g for g, _, _ in jaws)
        print("   jaw vs real: median %.0f deg, p90 %.0f, max %.0f; worst: %s" % (js[len(js) // 2], js[int(len(js) * 0.9)], js[-1], ", ".join("%.0f@%s(t%.1f)" % (g, c, t) for g, c, t in jaws[:4])))

print(lua("A", "return 'A as before (not fighting)'"))
print(lua("B", "if BOT_WALK then BOT_WALK.follow2 = true end return 'B as before (not fighting)'"))
counted = [f for f in FIG if f["moving"] >= 100]
back = max((f["back"] / f["moving"] for f in counted), default=1.0)
p10 = min((f["p10"] for f in counted if f["p10"] is not None), default=0.0)
p90 = max((f["p90"] for f in counted if f["p90"] is not None), default=9.0)
jm = max((f["jaw_med"] for f in counted if f["jaw_med"] is not None), default=180.0)
j90 = max((f["jaw_p90"] for f in counted if f["jaw_p90"] is not None), default=180.0)
jw = max((f["jumps"] for f in FIG), default=0)
rows = [("at least one copy moved 100+ frames (%d)" % len(counted), len(counted) >= 1),
        ("backward steps in at most 2%% of moving frames (worst copy %.1f%%)" % (back * 100), back <= 0.02),
        ("speed over the real one's: 10th percentile >= 0.6 (%.2f), 90th <= 1.6 (%.2f)" % (p10, p90), p10 >= 0.6 and p90 <= 1.6),
        ("jaw against the real one's: median <= 5 deg (%.0f), 90th percentile <= 12 (%.0f)" % (jm, j90), jm <= 5 and j90 <= 12),
        ("jumps (0.5 m+ in a frame, the real one under 0.25 m): at most 1 per copy (worst %d)" % jw, jw <= 1)]
for name, ok in rows:
    print(("PASS " if ok else "FAIL ") + name)
print("TBS %d/%d" % (sum(1 for _, ok in rows if ok), len(rows)))
sys.exit(0 if all(ok for _, ok in rows) else 1)
