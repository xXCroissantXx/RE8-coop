"""t_ghost_smooth.py (dev test, two bots, slot 3 - the village start): the friend's body moves like the friend
(playtest: "movement looking jittery in general (walking, running)"; owner 2026-12-01: "the animations for the other
person ... appear jittery did the other jittery animations ever get addressed" - not then).
B walks and runs a route (the game's own walking, bot_walk.lua's BOT_WALK.target: it jogs while the point is over 7 m
away); A stands. For the route, every frame: in B its player's place (B's clock); in A the friend's body (B as A draws
it) just before drawing (PrepareRendering), with A's estimate of B's clock (coop8_ghost_friend_clock), and the legs'
clip it plays.
PASS, over the frames B moves (real speed over 0.1 s at least 0.5 m/s):
  - backward steps (2 cm or more against the real motion) in at most 2% of them
  - speed, the body's per frame over the real one's (over 0.1 s around it): 10th percentile >= 0.6, 90th <= 1.6
  - jumps (0.3 m or more in a frame, the real one under 0.15 m in it): none
  - the legs' clip: at most 1 change back to the clip it left within 0.3 s (a flicker) per 10 s of moving

    python -I t_ghost_smooth.py
"""
import bisect, collections, math, os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402


def lua(c, code, t=15):
    ok, r = v8bots.lua(c, code, t)
    return (str(r) if ok else "ERR " + str(r)).strip()


POS = "local p = B.player():call('get_Transform'):call('get_Position') return string.format('%.3f %.3f %.3f', p.x, p.y, p.z)"
b0 = [float(x) for x in lua("B", POS).split()]
shown = lua("A", "local g, s = coop8_ghost_body() return tostring(g ~= nil and s)")
if len(b0) != 3 or shown != "true":
    print("SKIP B's player or its body in A isn't there (B at %s, A draws it: %s) - load slot 3 in both" % (b0, shown))
    sys.exit(3)
# the route: a square of 9 m round B's start, twice (each leg over 7 m: a jog, then a walk in its last 7 m)
R = 9.0
ROUTE = [(b0[0] + R, b0[2]), (b0[0] + R, b0[2] + R), (b0[0], b0[2] + R), (b0[0], b0[2])] * 2
print(lua("B", "if BOT_FIGHT then BOT_FIGHT.on = false end BOT_WALK.follow2 = true BOT_WALK.no_stuck = true return 'B walks'"))
REC_B = """local ME = { t0 = os.clock(), rows = {} }
TGB = ME
re.on_frame(function()
  if TGB ~= ME or ME.done then return end
  local now = os.clock()
  if now - ME.t0 > 60 then ME.done = true return end
  pcall(function()
    local p = B.player():call('get_Transform'):call('get_Position')
    if #ME.rows < 20000 then ME.rows[#ME.rows + 1] = string.format('%.4f|%.3f|%.3f|%.3f', now, p.x, p.y, p.z) end
  end)
end)
return 'recording B'"""
REC_A = """local ME = { t0 = os.clock(), rows = {} }
TGA = ME
local l0, root
re.on_pre_application_entry('PrepareRendering', function()
  if TGA ~= ME or ME.done then return end
  local now = os.clock()
  if now - ME.t0 > 60 then ME.done = true return end
  pcall(function()
    local g, s = coop8_ghost_body()
    if not g then return end
    if g ~= root then root, l0 = g, g:call('getComponent(System.Type)', sdk.typeof('via.motion.Motion')):call('getLayer', 0) end
    local p = g:call('get_Transform'):call('get_Position')
    local fn = coop8_ghost_friend_clock and coop8_ghost_friend_clock(now) or -1
    if #ME.rows < 20000 then
      ME.rows[#ME.rows + 1] = string.format('%.4f|%.4f|%.3f|%.3f|%.3f|%s|%s/%s', now, fn, p.x, p.y, p.z, tostring(s),
        tostring(l0 and l0:call('get_MotionBankID')), tostring(l0 and l0:call('get_MotionID')))
    end
  end)
end)
return 'recording A'"""
print(lua("A", REC_A))
print(lua("B", REC_B))
t_start = time.time()
for i, (x, z) in enumerate(ROUTE):
    print(lua("B", "BOT_WALK.target = { px = %f, py = %f, pz = %f } return 'leg %d'" % (x, b0[1], z, i)))
    t_leg = time.time()
    while time.time() - t_leg < 9:
        time.sleep(0.4)
        p = [float(v) for v in lua("B", POS).split()]
        if len(p) == 3 and math.hypot(p[0] - x, p[2] - z) < 2.5:
            break
print(lua("B", "BOT_WALK.target = nil BOT_WALK.no_stuck = nil return 'B back to following'"))
secs = time.time() - t_start
time.sleep(1.0)
print(lua("A", "TGA.done = true return 'A stopped'"))
print(lua("B", "TGB.done = true return 'B stopped'"))
data = {}
for c, g in (("A", "TGA"), ("B", "TGB")):
    rows, i = [], 1
    while True:
        r = lua(c, "local t = {} for k = %d, math.min(%d, #%s.rows) do t[#t + 1] = %s.rows[k] end return #%s.rows .. '#' .. table.concat(t, ';')" % (i, i + 1999, g, g, g), 30)
        total, _, body = r.partition("#")
        if body: rows.extend(body.split(";"))
        i += 2000
        if not total.isdigit() or i > int(total): break
    data[c] = rows
    print(c, len(rows), "rows")
if os.environ.get("TGS_DUMP"):
    for c in "AB":
        with open(os.path.join(os.environ["TGS_DUMP"], c + ".txt"), "w") as fh:
            fh.write(chr(10).join(data[c]))
B = []
for l in data["B"]:
    f = l.split("|")
    if len(f) == 4: B.append(dict(t=float(f[0]), p=tuple(float(x) for x in f[1:4])))
A = []
for l in data["A"]:
    f = l.split("|")
    if len(f) == 7 and f[5] == "true" and float(f[1]) > 0:
        A.append(dict(t=float(f[0]), fn=float(f[1]), p=tuple(float(x) for x in f[2:5]), clip=f[6]))
bts = [r["t"] for r in B]


def b_pos(t):
    i = bisect.bisect_left(bts, t)
    if i <= 0: return B[0]["p"]
    if i >= len(B): return B[-1]["p"]
    a, b = B[i - 1], B[i]
    k = (t - a["t"]) / ((b["t"] - a["t"]) or 1)
    return tuple(x + (y - x) * k for x, y in zip(a["p"], b["p"]))


def sub(a, b): return tuple(x - y for x, y in zip(a, b))
def norm(a): return math.sqrt(sum(x * x for x in a))
def dot(a, b): return sum(x * y for x, y in zip(a, b))


if len(A) < 300 or len(B) < 300:
    print("FAIL too few rows (A %d, B %d)" % (len(A), len(B)))
    sys.exit(1)
best = None
for L in [x * 0.02 for x in range(0, 21)]:
    errs = sorted(norm(sub(r["p"], b_pos(r["fn"] - L))) for r in A)
    m = errs[len(errs) // 2]
    if not best or m < best[1]: best = (L, m, errs)
L, med, errs = best
back, moving, ratios, jumps, eg = 0, 0, [], 0, []
for i in range(1, len(A)):
    r0, r1 = A[i - 1], A[i]
    dt = r1["t"] - r0["t"]
    if dt <= 0 or dt > 0.1: continue
    step = sub(r1["p"], r0["p"])
    vel = tuple((x - y) / 0.1 for x, y in zip(b_pos(r1["fn"] - L + 0.05), b_pos(r1["fn"] - L - 0.05)))
    sv = norm((vel[0], 0, vel[2]))
    va = tuple(x * dt for x in vel)
    if norm(step) >= 0.3 and norm(va) < 0.15:
        jumps += 1
        if len(eg) < 4: eg.append("jump %.2f m at t%.2f (real %.2f m)" % (norm(step), r1["t"] - A[0]["t"], norm(va)))
    if sv >= 0.5:
        moving += 1
        along = dot((step[0], 0, step[2]), (vel[0], 0, vel[2])) / sv
        if along < -0.02:
            back += 1
            if len(eg) < 8: eg.append("%.3f m back at t%.2f" % (-along, r1["t"] - A[0]["t"]))
        ratios.append(norm((step[0], 0, step[2])) / dt / sv)
ratios.sort()
p10 = ratios[int(len(ratios) * 0.1)] if ratios else 0
p50 = ratios[len(ratios) // 2] if ratios else 0
p90 = ratios[int(len(ratios) * 0.9)] if ratios else 9
# the legs' clip: changes, and flickers (back to the clip it left within 0.3 s) while moving
changes, flicks, last_change = [], 0, None
for i in range(1, len(A)):
    if A[i]["clip"] != A[i - 1]["clip"]:
        changes.append((A[i]["t"], A[i - 1]["clip"], A[i]["clip"]))
for k in range(1, len(changes)):
    t0, a0, b0c = changes[k - 1]
    t1, a1, b1 = changes[k]
    if t1 - t0 <= 0.3 and b1 == a0:
        flicks += 1
move_secs = moving / 60.0
clips = collections.Counter(r["clip"] for r in A)
print("lag %.2f s, off median %.2f m p90 %.2f max %.2f | moving frames %d (%.0f s), back steps %d | speed ratio p10 %.2f p50 %.2f p90 %.2f | jumps %d" % (
    L, med, errs[int(len(errs) * 0.9)], errs[-1], moving, move_secs, back, p10, p50, p90, jumps))
print("legs: %d clip changes, %d flickers; clips %s" % (len(changes), flicks, ", ".join("%s x%d" % kv for kv in clips.most_common(6))))
for e in eg: print("   " + e)
rows = [("B moved 300+ frames (%d)" % moving, moving >= 300),
        ("backward steps in at most 2%% of moving frames (%.1f%%)" % (100.0 * back / max(1, moving)), back <= 0.02 * max(1, moving)),
        ("speed over the real one's: 10th percentile >= 0.6 (%.2f), 90th <= 1.6 (%.2f)" % (p10, p90), p10 >= 0.6 and p90 <= 1.6),
        ("jumps: none (%d)" % jumps, jumps == 0),
        ("legs' clip flickers: at most 1 per 10 s of moving (%d in %.0f s)" % (flicks, move_secs), flicks <= max(1, move_secs / 10.0))]
for name, ok in rows:
    print(("PASS " if ok else "FAIL ") + name)
print("TGS2 %d/%d" % (sum(1 for _, ok in rows if ok), len(rows)))
sys.exit(0 if all(ok for _, ok in rows) else 1)
