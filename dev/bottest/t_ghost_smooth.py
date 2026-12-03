"""t_ghost_smooth.py (dev test, two bots, slot 3 - the village start): the friend's body moves like the friend
(playtest: "movement looking jittery in general (walking, running)"; owner 2026-12-01: "the animations for the other
person ... appear jittery did the other jittery animations ever get addressed" - not then).
B jogs back and forth on open ground at the village start (the game's own running: bot_walk.lua's BOT_WALK.target,
force_run); A stands by. Every frame, just before drawing (PrepareRendering): in B its player's place, at B's game time
(the game's own frame times added up: via.Application ElapsedSecond, what the game moves everything by); in A the
friend's body (B as A draws it), with A's estimate of B's clock (coop8_ghost_friend_clock), the frame's time
(ElapsedSecond) and the legs' clip it plays.
PASS, over the frames B moves (real speed over 0.1 s at least 0.5 m/s):
  - backward steps (2 cm or more against the real motion) in at most 2% of them
  - speed, the body's per frame (over the frame's time) over the real one's (over 0.1 s around it): 10th percentile
    >= 0.6, 90th <= 1.6
  - the same while B jogs steadily (2 m/s or more, within 15% of it 0.25 s before and after): 10th percentile >= 0.8,
    90th <= 1.25 (2026-12-02: 0.49 and 1.38 - frame to frame the body went at half the speed and then more: it was
    placed by os.clock at a moment of the frame that wanders 5-20 ms, while everything else moves by the frame's time)
  - jumps (0.3 m or more in a frame, the real one under 0.15 m in it): none
  - the legs' clip: at most 1 change back to the clip it left within 0.3 s (a flicker) per 10 s of moving
  - while jogging steadily, at most 1% of frames outside 0.7-1.4 (review 2026-12-02: the percentiles alone let a body
    that stood still one frame in 11 and caught up the next pass)
  - B's handgun in hand (asked for first) and its long gun on its back, as A draws them: on this frame's hand / back
    (the model against the joint it hangs from, at the offset it keeps): 90th percentile 0.5 cm or less over 300+
    moving frames (review 2026-12-02: placed after the drawing was prepared, from the joints of a body now placed
    before it, they sat on the last frame's hand - 1.5-4 cm off at a jog on the bots, a frame's step)

With TGS_STALL=1, A stalls about once a second while it records (a spin in re.on_frame, 70 ms and 0.25 s in turn):
the game makes the time up over the next frames (ElapsedSecond at its 33.3 ms cap), and the friend's body goes on with
it (v0.5.8: placed by the frame clock, which a stall put on the wall, it jumped ahead by the stall - 0.37 m at a jog
for 76 ms - then went at half the world's speed while the game made the time up; t_draw_clock_step). The same rows
pass; A's frames of more than 0.1 s are left out as before.

With TGS_SLOW=<ms>, A spins that long every frame while it records (30: frames of ~45 ms, ~22 fps - a slow PC): the
game's time then falls behind the wall's for good (ElapsedSecond at its 33.3 ms cap, the time owed dropped at ~0.8 s),
and the friend's body keeps up with the wall - the friend's real pace - instead (v0.5.8: kept with the game's time, it
jumped ~0.8 s each time the game dropped it; t_draw_clock_step). A frame's time is then the longer of ElapsedSecond and
the wall's own step (each frame's start by os.clock), and a jump is also a step of 0.3 m or more over 2.5 times the
real one in it (at ~22 fps a jog moves 0.18 m a frame). The same rows pass (150 steady jog frames are enough).

B's own hitches are left out: where B's game runs 5+ frames at its 33.3 ms cap (making up a stall of 0.1 s or more),
A's frames drawn from 0.05 s before to 0.15 s after are left out of every check above, and counted. B's samples carry
its frame clock, which the stall puts on the wall while B's world stands still: A draws B as B's own screen went, still
and then fast, while B's game time (what B's rows here go by) runs on (bots 2026-12-02: right after a load, B's game
hitched ~0.7 s as it started jogging - 77 of 564 steady frames outside 0.7-1.4 and 3 backward steps, all but one frame
drawn from it; the clock A draws by stepped 1.00 of the frame's time throughout).

    python -I t_ghost_smooth.py                 record on the bots and check (TGS_DUMP=DIR: save the rows there)
    python -I t_ghost_smooth.py --dump DIR      check the rows a run saved (same options: TGS_SLOW for a TGS_SLOW run)
"""
import bisect, collections, math, os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402


def lua(c, code, t=15):
    ok, r = v8bots.lua(c, code, t)
    return (str(r) if ok else "ERR " + str(r)).strip()


POS = "local p = B.player():call('get_Transform'):call('get_Position') return string.format('%.3f %.3f %.3f', p.x, p.y, p.z)"
# open ground at the village start (slot 3): B jogs from START to END and back without running into anything
# (probed 2026-12-02: 16.8 m in a straight line at 4 m/s); A stands by START
START, END, A_SPOT = (13.64, -35.25, 90.53), (26.0, -35.0, 79.2), (15.0, -35.25, 92.0)
STALL = os.environ.get("TGS_STALL") == "1"
SLOW = float(os.environ.get("TGS_SLOW", "0"))      # ms A spins every frame while it records
STEADY_MIN = 150 if SLOW else 300                    # (long frames: fewer of them in the same jog)
DUMP_IN = sys.argv[2] if len(sys.argv) > 2 and sys.argv[1] == "--dump" else None
if DUMP_IN:
    # the rows a run saved with TGS_DUMP, analysed again (no bots needed)
    data = {}
    for c in "AB":
        with open(os.path.join(DUMP_IN, c + ".txt"), encoding="utf-8") as fh:
            data[c] = fh.read().split(chr(10))
else:
    b0 = [float(x) for x in lua("B", POS).split()]
    if len(b0) != 3 or math.hypot(b0[0] - START[0], b0[2] - START[2]) > 80:
        print("SKIP B isn't at the village start (B at %s) - load slot 3 in both" % b0)
        sys.exit(3)
    lua("B", "if BOT_FIGHT then BOT_FIGHT.on = false end BOT_WALK.target = nil B.warp(%f, %f, %f) return 1" % START)
    lua("A", "B.warp(%f, %f, %f) return 1" % A_SPOT)
    time.sleep(1.5)
    shown = lua("A", "local g, s = coop8_ghost_body() return tostring(g ~= nil and s)")
    if shown != "true":
        print("SKIP B's body in A isn't there (A draws it: %s) - load slot 3 in both" % shown)
        sys.exit(3)
    ROUTE = [END, START] * 3
    # B's handgun in hand (its long gun goes on its back): the models A hangs on B's body are checked too
    TAKE_HANDGUN = """local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
local u
for _, c in ipairs(B.player():call('get_Components'):get_elements()) do
  if c:get_type_definition():get_full_name():find('^app.PlayerUpdater') then u = c end
end
local items = sdk.get_managed_singleton('app.InventoryManager'):call('get_activeInventory'):call('get_items')
for i = 0, items:call('get_Count') - 1 do
  local it = items:call('get_Item', i)
  if safe(function() return it:get_type_definition():get_name() end) == 'WeaponGunCore' then
    local go = safe(it.get_field, it, '<owner>k__BackingField')
    local m = go and safe(go.call, go, 'getComponent(System.Type)', sdk.typeof('via.render.Mesh'))
    local p = m and safe(function() return m:call('getMesh'):call('get_ResourcePath') end)
    if p and p:lower():find('handgun', 1, true) then
      u:call('get_playerWeaponChange'):call('requestUseItem', it, false, false)
      return 'B takes its handgun'
    end
  end
end
return 'B has no handgun'"""
    print(lua("B", TAKE_HANDGUN))
    time.sleep(2.0)
    print(lua("B", "BOT_WALK.follow2 = true BOT_WALK.no_stuck = true BOT_WALK.force_run = true return 'B jogs'"))
    # B's game time: its frame times added up from os.clock at the start (what the game moved B by)
    REC_B = """local td, app = sdk.find_type_definition('via.Application'), sdk.get_native_singleton('via.Application')
local ME = { t0 = os.clock(), rows = {} }
ME.gt = ME.t0
TGB = ME
re.on_pre_application_entry('PrepareRendering', function()
  if TGB ~= ME or ME.done then return end
  if os.clock() - ME.t0 > 90 then ME.done = true return end
  pcall(function()
    ME.gt = ME.gt + sdk.call_native_func(app, td, 'get_ElapsedSecond()')
    local p = B.player():call('get_Transform'):call('get_Position')
    if #ME.rows < 20000 then ME.rows[#ME.rows + 1] = string.format('%.5f|%.3f|%.3f|%.3f', ME.gt, p.x, p.y, p.z) end
  end)
end)
return 'recording B'"""
    REC_A = """local td, app = sdk.find_type_definition('via.Application'), sdk.get_native_singleton('via.Application')
local ME = { t0 = os.clock(), rows = {}, stalls = 0, next_stall = os.clock() + 1.0 }
TGA = ME
if STALL_ON then
  re.on_frame(function()
    if TGA ~= ME or ME.done then return end
    local now = os.clock()
    if now < ME.next_stall then return end
    ME.stalls = ME.stalls + 1
    local s = (ME.stalls % 2 == 1) and 0.07 or 0.25
    while os.clock() - now < s do end
    ME.next_stall = os.clock() + 0.8 + math.random() * 0.4
  end)
end
if SLOW_S > 0 then
  re.on_frame(function()
    if TGA ~= ME or ME.done then return end
    local now = os.clock()
    while os.clock() - now < SLOW_S do end
  end)
end
local l0, root
local scene = sdk.call_native_func(sdk.get_native_singleton('via.SceneManager'), sdk.find_type_definition('via.SceneManager'), 'get_CurrentScene')
local look_t, models = -1, {}
local function drawn(go) local ok, d = pcall(go.call, go, 'get_DrawSelf') return ok and d == true end
local function find(name)
  for _, tr in ipairs(scene:call('findComponents(System.Type)', sdk.typeof('via.Transform')):get_elements()) do
    local go = tr:call('get_GameObject')
    if go and go:call('get_Name') == name and drawn(go) then return go end
  end
end
local function v3(v) return v and string.format('%.5f,%.5f,%.5f', v.x, v.y, v.z) or '-' end
local function model_pos(name)
  local go = models[name]
  if not (go and drawn(go)) then return nil end
  return go:call('get_Transform'):call('get_Position')
end
re.on_pre_application_entry('PrepareRendering', function()
  if TGA ~= ME or ME.done then return end
  local now = os.clock()
  if now - ME.t0 > 90 then ME.done = true return end
  pcall(function()
    local g, s = coop8_ghost_body()
    if not g then return end
    if g ~= root then root, l0 = g, g:call('getComponent(System.Type)', sdk.typeof('via.motion.Motion')):call('getLayer', 0) end
    local tr = g:call('get_Transform')
    local p = tr:call('get_Position')
    local el = sdk.call_native_func(app, td, 'get_ElapsedSecond()')
    local w0 = now - sdk.call_native_func(app, td, 'get_CurrentElapsedTimeMillisecond()') / 1000   -- this frame's start
    if now - look_t > 1.0 and not (models.gun and drawn(models.gun) and models.back and drawn(models.back)) then
      look_t = now
      models.gun = models.gun and drawn(models.gun) and models.gun or find('coop8_friend_weapon')
      models.back = models.back and drawn(models.back) and models.back or find('coop8_friend_backgun')
    end
    models.coop8_friend_weapon, models.coop8_friend_backgun = models.gun, models.back
    local rq = tr:call('get_Rotation')
    local j, sp = tr:call('getJointByName', 'R_Wep'), tr:call('getJointByName', 'Spine_2')
    local jp, jq = j and j:call('get_Position'), j and j:call('get_Rotation')
    local hand = jp and jq and string.format('%.5f,%.5f,%.5f,%.6f,%.6f,%.6f,%.6f', jp.x, jp.y, jp.z, jq.x, jq.y, jq.z, jq.w) or '-'
    local extra = string.format('%.6f,%.6f,%.6f,%.6f', rq.x, rq.y, rq.z, rq.w) .. '|' .. v3(model_pos('coop8_friend_weapon')) .. '|' .. hand
      .. '|' .. v3(model_pos('coop8_friend_backgun')) .. '|' .. v3(sp and sp:call('get_Position'))
    local clk = coop8_draw_clock or coop8_frame_clock       -- (the moment the body is drawn at: v0.5.8's draw clock)
    local fn = coop8_ghost_friend_clock and coop8_ghost_friend_clock(clk and clk() or now) or -1
    if #ME.rows < 20000 then
      ME.rows[#ME.rows + 1] = string.format('%.4f|%.5f|%.5f|%.5f|%.5f|%s|%s/%s|%.5f|', now, fn, p.x, p.y, p.z, tostring(s),
        tostring(l0 and l0:call('get_MotionBankID')), tostring(l0 and l0:call('get_MotionID')), el) .. extra .. string.format('|%.5f', w0)
    end
  end)
end)
return 'recording A'"""
    print(lua("A", REC_A.replace("STALL_ON", "true" if STALL else "false").replace("SLOW_S", repr(SLOW / 1000.0))))
    print(lua("B", REC_B))
    t_start = time.time()
    for i, (x, y, z) in enumerate(ROUTE):
        print(lua("B", "BOT_WALK.target = { px = %f, py = %f, pz = %f } return 'leg %d'" % (x, y, z, i)))
        t_leg = time.time()
        while time.time() - t_leg < 9:
            time.sleep(0.4)
            p = [float(v) for v in lua("B", POS).split()]
            if len(p) == 3 and math.hypot(p[0] - x, p[2] - z) < 2.5:
                break
    print(lua("B", "BOT_WALK.target = nil BOT_WALK.no_stuck = nil BOT_WALK.force_run = nil return 'B back to following'"))
    secs = time.time() - t_start
    time.sleep(1.0)
    print(lua("A", "TGA.done = true return 'A stopped, ' .. TGA.stalls .. ' stalls'"))
    print(lua("B", "TGB.done = true return 'B stopped'"))
    data = {}
    for c, g in (("A", "TGA"), ("B", "TGB")):
        rows, i = [], 1
        while True:
            r = lua(c, "local t = {} for k = %d, math.min(%d, #%s.rows) do t[#t + 1] = %s.rows[k] end return #%s.rows .. '#' .. table.concat(t, ';')" % (i, i + 499, g, g, g), 30)
            total, _, body = r.partition("#")
            if body: rows.extend(body.split(";"))
            i += 500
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
def nums(x): return None if x in ("-", "") else tuple(float(v) for v in x.split(","))
A = []
for l in data["A"]:
    f = l.split("|")
    if len(f) == 14 and f[5] == "true" and float(f[1]) > 0:
        A.append(dict(t=float(f[0]), fn=float(f[1]), p=tuple(float(x) for x in f[2:5]), clip=f[6], el=float(f[7]),
                      rq=nums(f[8]), gun=nums(f[9]), hand=nums(f[10]), back=nums(f[11]), spine=nums(f[12]), w=float(f[13])))
bts = [r["t"] for r in B]


def b_pos(t):
    i = bisect.bisect_left(bts, t)
    if i <= 0: return B[0]["p"]
    if i >= len(B): return B[-1]["p"]
    a, b = B[i - 1], B[i]
    k = (t - a["t"]) / ((b["t"] - a["t"]) or 1)
    return tuple(x + (y - x) * k for x, y in zip(a["p"], b["p"]))


def sub(a, b): return tuple(x - y for x, y in zip(a, b))
def add(a, b): return tuple(x + y for x, y in zip(a, b))
def norm(a): return math.sqrt(sum(x * x for x in a))
def dot(a, b): return sum(x * y for x, y in zip(a, b))
def qconj(q): return (-q[0], -q[1], -q[2], q[3])
def qrot(q, v):                       # q = (x, y, z, w)
    x, y, z, w = q
    tx, ty, tz = 2 * (y * v[2] - z * v[1]), 2 * (z * v[0] - x * v[2]), 2 * (x * v[1] - y * v[0])
    return (v[0] + w * tx + (y * tz - z * ty), v[1] + w * ty + (z * tx - x * tz), v[2] + w * tz + (x * ty - y * tx))
def median3(vs): return tuple(sorted(v[k] for v in vs)[len(vs) // 2] for k in range(3))


# a model A hangs on B's body: where it keeps itself from its joint (in the joint's frame for the gun in hand, the
# body's for the one on the back), the median over the frames; then each moving frame's distance from that
FIT = {
    "hand": (lambda r: r["gun"] and r["hand"], lambda r: r["hand"][:3], lambda r: r["hand"][3:], lambda r: r["gun"]),
    "back": (lambda r: r["back"] and r["spine"] and r["rq"], lambda r: r["spine"], lambda r: r["rq"], lambda r: r["back"]),
}
OFS = {}
for k, (has, jp, jq, mp) in FIT.items():
    locs = [qrot(qconj(jq(r)), sub(mp(r), jp(r))) for r in A if has(r)]
    OFS[k] = median3(locs) if locs else None
model_err = {"hand": [], "back": []}


if len(A) < 300 or len(B) < 300:
    print("FAIL too few rows (A %d, B %d)" % (len(A), len(B)))
    sys.exit(1)
best = None
for L in [x * 0.01 for x in range(0, 41)]:
    errs = sorted(norm(sub(r["p"], b_pos(r["fn"] - L))) for r in A)
    m = errs[len(errs) // 2]
    if not best or m < best[1]: best = (L, m, errs)
L, med, errs = best
# B's own hitches: runs of 5+ frames at its game's 33.3 ms cap - its game making up a stall of 0.1 s or more. B's
# samples carry its frame clock, which a stall puts on the wall while B's world stands still, so A draws B as B's own
# screen went - still, then fast while B's game makes the time up - while B's game time, which B's rows here go by, runs
# on. A's frames drawn from one (0.05 s before it to 0.15 s after) are left out.
hitches, run = [], []
for ba, bb in zip(B, B[1:]):
    if bb["t"] - ba["t"] >= 0.033: run.append((ba["t"], bb["t"]))
    else:
        if len(run) >= 5: hitches.append((run[0][0] - 0.05, run[-1][1] + 0.15))
        run = []
if len(run) >= 5: hitches.append((run[0][0] - 0.05, run[-1][1] + 0.15))


def rspeed(t, w):
    a, b = b_pos(t + w / 2), b_pos(t - w / 2)
    return math.hypot(a[0] - b[0], a[2] - b[2]) / w


back, moving, ratios, steady, jumps, eg, move_secs = 0, 0, [], [], 0, [], 0.0
left_out = 0
for i in range(1, len(A)):
    r0, r1 = A[i - 1], A[i]
    dt = r1["el"]                     # this frame's time: what the game moved everything else by
    if SLOW: dt = max(dt, r1["w"] - r0["w"])   # (long frames: the game's time falls behind the wall's, the body keeps up with the wall)
    if dt <= 0 or dt > 0.1 or r1["t"] - r0["t"] > 0.1: continue
    if any(h0 <= r1["fn"] - L <= h1 for h0, h1 in hitches):
        left_out += 1
        continue
    step = sub(r1["p"], r0["p"])
    vel = tuple((x - y) / 0.1 for x, y in zip(b_pos(r1["fn"] - L + 0.05), b_pos(r1["fn"] - L - 0.05)))
    sv = norm((vel[0], 0, vel[2]))
    va = tuple(x * dt for x in vel)
    if norm(step) >= 0.3 and (norm(va) < 0.15 or (SLOW and norm(step) > 2.5 * norm(va))):
        jumps += 1
        if len(eg) < 4: eg.append("jump %.2f m at t%.2f (real %.2f m)" % (norm(step), r1["t"] - A[0]["t"], norm(va)))
    if sv >= 0.5:
        moving += 1
        move_secs += dt
        along = dot((step[0], 0, step[2]), (vel[0], 0, vel[2])) / sv
        if along < -0.02:
            back += 1
            if len(eg) < 8: eg.append("%.3f m back at t%.2f" % (-along, r1["t"] - A[0]["t"]))
        ratios.append(norm((step[0], 0, step[2])) / dt / sv)
        for k, (has, jp, jq, mp) in FIT.items():
            if OFS[k] and has(r1):
                model_err[k].append(norm(sub(mp(r1), add(jp(r1), qrot(jq(r1), OFS[k])))))
        t = r1["fn"] - L
        if sv >= 2.0 and abs(rspeed(t - 0.25, 0.2) - sv) <= 0.15 * sv and abs(rspeed(t + 0.25, 0.2) - sv) <= 0.15 * sv:
            steady.append(ratios[-1])
ratios.sort()
steady.sort()
s10 = steady[int(len(steady) * 0.1)] if steady else 0
s50 = steady[len(steady) // 2] if steady else 0
s90 = steady[int(len(steady) * 0.9)] if steady else 9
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
clips = collections.Counter(r["clip"] for r in A)
tails = sum(1 for x in steady if x < 0.7 or x > 1.4)
tail_pct = 100.0 * tails / max(1, len(steady))
mod = {}
for k, errs_k in model_err.items():
    errs_k.sort()
    mod[k] = (len(errs_k), errs_k[int(len(errs_k) * 0.9)] * 100 if errs_k else 99.0, errs_k[-1] * 100 if errs_k else 99.0)
print("lag %.2f s, off median %.2f m p90 %.2f max %.2f | moving frames %d (%.0f s), back steps %d | speed ratio p10 %.2f p50 %.2f p90 %.2f | jumps %d" % (
    L, med, errs[int(len(errs) * 0.9)], errs[-1], moving, move_secs, back, p10, p50, p90, jumps))
print("B's own hitches (5+ frames at its game's cap): %d; A's frames drawn from them left out: %d" % (len(hitches), left_out))
print("steady jog frames %d | speed ratio p10 %.2f p50 %.2f p90 %.2f" % (len(steady), s10, s50, s90))
print("legs: %d clip changes, %d flickers; clips %s" % (len(changes), flicks, ", ".join("%s x%d" % kv for kv in clips.most_common(6))))
print("steady frames outside 0.7-1.4: %d (%.1f%%) | gun in hand: %d moving frames, off its hand p90 %.2f cm max %.2f | gun on the back: %d, p90 %.2f cm max %.2f" % (
    tails, tail_pct, mod["hand"][0], mod["hand"][1], mod["hand"][2], mod["back"][0], mod["back"][1], mod["back"][2]))
for e in eg: print("   " + e)
rows = [("B moved 300+ frames (%d)" % moving, moving >= 300),
        ("backward steps in at most 2%% of moving frames (%.1f%%)" % (100.0 * back / max(1, moving)), back <= 0.02 * max(1, moving)),
        ("speed over the real one's: 10th percentile >= 0.6 (%.2f), 90th <= 1.6 (%.2f)" % (p10, p90), p10 >= 0.6 and p90 <= 1.6),
        ("B jogged steadily %d+ frames (%d)" % (STEADY_MIN, len(steady)), len(steady) >= STEADY_MIN),
        ("while jogging steadily: 10th percentile >= 0.8 (%.2f), 90th <= 1.25 (%.2f)" % (s10, s90), s10 >= 0.8 and s90 <= 1.25),
        ("jumps: none (%d)" % jumps, jumps == 0),
        ("legs' clip flickers: at most 1 per 10 s of moving (%d in %.0f s)" % (flicks, move_secs), flicks <= max(1, move_secs / 10.0)),
        ("while jogging steadily: at most 1%% of frames outside 0.7-1.4 (%.1f%%)" % tail_pct, len(steady) > 0 and tail_pct <= 1.0),
        ("the gun in hand on this frame's hand: 90th percentile <= 0.5 cm over 300+ moving frames (%.2f cm, %d)" % (mod["hand"][1], mod["hand"][0]),
         mod["hand"][0] >= 300 and mod["hand"][1] <= 0.5),
        ("the gun on the back on this frame's back: 90th percentile <= 0.5 cm over 300+ moving frames (%.2f cm, %d)" % (mod["back"][1], mod["back"][0]),
         mod["back"][0] >= 300 and mod["back"][1] <= 0.5)]
for name, ok in rows:
    print(("PASS " if ok else "FAIL ") + name)
print("TGS4 %d/%d" % (sum(1 for _, ok in rows if ok), len(rows)))
sys.exit(0 if all(ok for _, ok in rows) else 1)
