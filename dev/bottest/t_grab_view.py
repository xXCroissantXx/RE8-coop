"""t_grab_view.py (dev test, two bots, the barn fight save): a lycan's grab on bot A, as bot B sees it (owner 2026-11-30:
"the lychan grab animations are not syncs between games"). Bot B, 2026-12-01, before: A's body was posed by the pose
stream, but B's copy of the grabbing lycan stood on a roof 10 m off playing its own bank 0 clip 0 (the grab's clip in
A's game names bank 0 clip 0 too, of the grab's own list).
Load the barn fight first (load_slot.py A latest tps, load_slot.py B latest tps). A (no god mode, not fighting) stays
in the fight; the story is pushed to the attack; B parks 24 m away so A's game takes the lycans near A, then stands
8 m in front of A facing it; the lycans A's game runs are provoked every 20 s. A records its player's and the nearest
lycan's joints every frame on its own clock; while a lycan's grab holds A, B's drawn poses are compared with A's at
the moment B draws them (B draws the friend DELAY s behind, blended: coop8_ghost_render_time, on A's clock), and B's
view is saved (SHOTS folder, optional).
PASS, over the grab samples:
  - B's copy of A's body: the median of the worst compared joint's angle to A's within 20 degrees
  - B's copy of the grabbing lycan: followed (a puppet) and within 1.5 m of A's lycan in >= 70% of them
  - B's copy of the grabbing lycan: the median of the worst compared joint's angle to A's lycan's within 20 degrees

    python -I t_grab_view.py [shots folder]
"""
import math, os, re, subprocess, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402
SHOTS = sys.argv[1] if len(sys.argv) > 1 else None
LIMIT, WANT_GRABS = 240, 2
BODY_J = ["Spine_1", "Head", "L_UpperArm", "R_UpperArm", "R_Forearm", "L_Thigh"]
LYCAN_J = ["Spine_1", "Neck_1", "Head", "L_UpperArm", "R_UpperArm", "L_Forearm", "R_Forearm", "L_Thigh", "R_Thigh"]
GRAPPLE = re.compile(r"^ch\d+_\d+_ch\d+g\d+_")
# A's snapshot while it is grabbed (2026-12-01): over 1196 bytes CoopNet sends it reliably over Steam (legacy P2P's
# 1200-byte unreliable limit), and one lost packet holds back the later ones. Its size, and the poses' and the enemy
# lines' shares. Shown, not passed or failed: a fight's "e" lines alone can pass it (see coop8_enemies E_LINES_BUDGET).
SNAP_PARTS = r"""
local s = coop8_snap_text or ''
local pose, e, en, ep = 0, 0, 0, 0
for l in s:gmatch('[^\n]+') do
  if l:sub(1, 6) == 'posec ' or l:sub(1, 5) == 'pose ' then pose = pose + #l + 1
  elseif l:sub(1, 2) == 'e ' then e = e + #l + 1 en = en + 1
  elseif l:sub(1, 4) == 'epc ' or l:sub(1, 3) == 'ep ' then ep = ep + #l + 1 end
end
return string.format('%d %d %d %d %d', #s, pose, e, en, ep)"""
SNAP_MAX = 1196


def lua(c, code, t=15):
    ok, r = v8bots.lua(c, code, t)
    return (str(r) if ok else "ERR " + str(r)).strip()


def lua_list(names):
    return "{" + ",".join("'%s'" % n for n in names) + "}"


JOINTS_FN = """local function joints(go, names)
  local tr = go:call('get_Transform')
  local o = {}
  for _, n in ipairs(names) do
    local j = tr:call('getJointByName', n)
    local q = j and j:call('get_LocalRotation')
    if q then o[#o + 1] = string.format('%s=%.4f,%.4f,%.4f,%.4f', n, q.x, q.y, q.z, q.w) end
  end
  return table.concat(o, ' ')
end
"""
A_STATE = JOINTS_FN + """local go = B.player()
local l0 = go:call('getComponent(System.Type)', sdk.typeof('via.motion.Motion')):call('getLayer', 0)
local key = (l0:call('get_Jacked') == true and jack_key_for) and jack_key_for(go) or '-'
local p = go:call('get_Transform'):call('get_Position')
local best, bd
for id, e in pairs(coop8_enemies.tracked) do
  local ok, ep = pcall(function() return e.go:call('get_Transform'):call('get_Position') end)
  if ok and ep and not e.dead and ep.y > -90 then
    local d = math.sqrt((ep.x - p.x) ^ 2 + (ep.y - p.y) ^ 2 + (ep.z - p.z) ^ 2)
    if not bd or d < bd then best, bd = id, d end
  end
end
local out = string.format('KEY %s\\nAT %.3f %.3f %.3f\\nBODY %s', tostring(key), p.x, p.y, p.z, joints(go, BODY_J))
if best then
  local e = coop8_enemies.tracked[best]
  local ep = e.go:call('get_Transform'):call('get_Position')
  out = out .. string.format('\\nLYCAN %s %.3f %.3f %.3f\\nLJ %s', best, ep.x, ep.y, ep.z, joints(e.go, LYCAN_J))
end
return out""".replace("BODY_J", lua_list(BODY_J)).replace("LYCAN_J", lua_list(LYCAN_J))
B_VIEW = JOINTS_FN + """local root, shown = coop8_ghost_body()
local out = 'STREAM ' .. tostring(coop8_ghost_pose_active and coop8_ghost_pose_active())
-- the moment B draws the friend at, on A's clock (the poses are drawn as they were then)
-- (the draw clock, v0.5.8: the moment remote things are drawn at; os.clock is up to 0.8 s off it in a slow game)
out = out .. '\\nRT ' .. tostring(coop8_ghost_render_time and coop8_ghost_render_time(coop8_draw_clock and coop8_draw_clock() or os.clock()))
if root then out = out .. '\\nBODY ' .. joints(root, BODY_J) end
local e = GRAB_ID and coop8_enemies.tracked[GRAB_ID]
if e then
  local pp = coop8_enemies.puppets[GRAB_ID]
  local ep = e.go:call('get_Transform'):call('get_Position')
  out = out .. string.format('\\nLYCAN %s %s %.3f %.3f %.3f', tostring(pp ~= nil), tostring(pp ~= nil and pp.ep_buf ~= nil and #pp.ep_buf > 0),
    ep.x, ep.y, ep.z) .. '\\nLJ ' .. joints(e.go, LYCAN_J)
end
return out""".replace("BODY_J", lua_list(BODY_J)).replace("LYCAN_J", lua_list(LYCAN_J))
# A records its player's and the nearest lycan's joints every frame on its own clock, so B's drawn pose (as it was at
# B's render moment, DELAY behind) is compared with A's at that same moment, not with A's of this instant.
A_REC = JOINTS_FN + """local ME = { t0 = os.clock(), buf = {} }
REC = ME
re.on_frame(function()
  if REC ~= ME or ME.done then return end
  local now = os.clock()
  if now - ME.t0 > REC_CAP then ME.done = true return end            -- (never outlives the test)
  pcall(function()
    local go = B.player()
    local p = go:call('get_Transform'):call('get_Position')
    local en = { t = now, body = joints(go, BODY_J) }
    local best, bd
    for id, e in pairs(coop8_enemies.tracked) do
      local ok, ep = pcall(function() return e.go:call('get_Transform'):call('get_Position') end)
      if ok and ep and not e.dead and ep.y > -90 then
        local d = (ep.x - p.x) ^ 2 + (ep.y - p.y) ^ 2 + (ep.z - p.z) ^ 2
        if d < 9 and (not bd or d < bd) then best, bd = id, d end
      end
    end
    if best then en.lid, en.lyc = best, joints(coop8_enemies.tracked[best].go, LYCAN_J) end
    ME.buf[#ME.buf + 1] = en
    while #ME.buf > 300 do table.remove(ME.buf, 1) end
  end)
end)
function REC_AT(rt)
  local best, bd
  for _, en in ipairs(REC.buf) do
    local d = math.abs(en.t - rt)
    if not bd or d < bd then best, bd = en, d end
  end
  if not best then return 'NONE' end
  return string.format('DT %.3f\\nBODY %s\\nLID %s\\nLJ %s', bd, best.body, tostring(best.lid), best.lyc or '')
end
return 'recording'""".replace("BODY_J", lua_list(BODY_J)).replace("LYCAN_J", lua_list(LYCAN_J))
FACE_A = """local fp = coop8_friend_pos and coop8_friend_pos(os.clock())
if not fp then return 'no friend' end
local me = B.player():call('get_Transform'):call('get_Position')
local th = math.atan(fp.px - me.x, fp.pz - me.z)
local u
for _, c in ipairs(B.player():call('get_Components'):get_elements()) do
  if c:get_type_definition():get_full_name():find('^app.PlayerUpdater') then u = c end
end
local cam = u and u:call('get_playerCamera')
return 'turned=' .. tostring(cam and pcall(cam.call, cam, 'set_cameraRotation', Quaternion.new(math.cos(th / 2), 0, math.sin(th / 2), 0)))"""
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


def parse(text):
    out = {}
    for line in text.split("\n"):
        k, _, v = line.partition(" ")
        out[k] = v
    return out


def joints(s):
    d = {}
    for tok in (s or "").split():
        n, _, q = tok.partition("=")
        try:
            d[n] = [float(x) for x in q.split(",")]
        except ValueError:
            pass
    return d


def angle(a, b):
    dot = abs(sum(x * y for x, y in zip(a, b)))
    return math.degrees(2 * math.acos(min(1.0, dot)))


def worst_angle(ja, jb, names):
    if not all(n in ja and n in jb for n in names):
        return None
    return max(angle(ja[n], jb[n]) for n in names)


# both in the barn fight (a load once left copy B in Chapter1 at the barn's spot, with no lycans: 2026-12-01 12:04)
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
print(lua("A", "B.god_off() coop8_enemies.friend_done = {} if BOT_WALK then BOT_WALK.follow2 = false end if BOT_FIGHT then BOT_FIGHT.on = false end return 'A ' .. B.state()"))
print(lua("B", "B.god_on() coop8_enemies.friend_done = {} if BOT_WALK then BOT_WALK.follow2 = false end if BOT_FIGHT then BOT_FIGHT.on = false end return 'B ' .. tostring(B.warp(-10.0, -45.2, 160.0))"))
print(lua("A", "local m = sdk.get_managed_singleton('app.LevelFlowManager') return 'push: ' .. tostring(pcall(m.call, m, 'sendNextNode', 'c02_1_BarnMain'))"))
time.sleep(8)
FRONT = "local tr = B.player():call('get_Transform') local p = tr:call('get_Position') local f = tr:call('get_Rotation') * Vector3f.new(0, 0, 1) return string.format('%.2f %.2f %.2f %.3f %.3f', p.x, p.y, p.z, f.x, f.z)"


def stand_in_front():
    try:
        x, y, z, fx, fz = map(float, lua("A", FRONT).split())
    except ValueError:
        return
    lua("B", "return tostring(B.warp(%f, %f, %f))" % (x + fx * 8, y, z + fz * 8))
    lua("B", FACE_A)


stand_in_front()
print(lua("A", "local REC_CAP = %d\n" % (LIMIT + 30) + A_REC))
t0 = time.time()
prov_t = place_t = 0
grabs, shots, last_name, samples, snaps = 0, 0, None, [], []
while time.time() - t0 < LIMIT and not (grabs >= WANT_GRABS and last_name is None):
    now = time.time()
    if now - prov_t > 20:
        prov_t = now
        print("%.0f s A: %s" % (now - t0, lua("A", PROVOKE)))
    a = parse(lua("A", A_STATE))
    key = a.get("KEY", "-")
    held = GRAPPLE.match(key) is not None
    if not held:
        if last_name:
            print("%.0f s grab over" % (now - t0))
            last_name = None
        if lua("A", "return tostring(coop8_revive and coop8_revive.downed)") == "true":
            print("%.0f s A is down: B goes over" % (now - t0))
            ap = a.get("AT", "").split()
            if len(ap) == 3:
                lua("B", "return tostring(B.warp(%s + 1.0, %s, %s))" % tuple(ap))
            place_t = now
        elif now - place_t > 6:
            place_t = now
            stand_in_front()
        time.sleep(0.4)
        continue
    name = key.split("@")[0]
    if name != last_name:
        grabs += 1
        print("=== grab %d at %.0f s: %s" % (grabs, now - t0, key))
        last_name = name
    lyc = a.get("LYCAN", "").split()
    gid = lyc[0] if lyc else None
    # B as drawn now, then A's recorded pose at B's render moment (on A's clock), then A now (still held? where?)
    b = parse(lua("B", ("GRAB_ID = %r\n" % gid if gid else "GRAB_ID = nil\n") + B_VIEW))
    rt = b.get("RT", "nil")
    at = parse(lua("A", "return REC_AT(%s)" % rt)) if rt != "nil" else {}
    a2 = parse(lua("A", A_STATE))
    if GRAPPLE.match(a2.get("KEY", "-")) is None:
        continue
    s = {"t": now - t0, "dt": float(at.get("DT", "9"))}
    s["body"] = worst_angle(joints(at.get("BODY")), joints(b.get("BODY")), BODY_J) if b.get("STREAM") == "true" and s["dt"] < 0.05 else None
    bl = b.get("LYCAN", "").split()
    al = a2.get("LYCAN", "").split()
    if bl and al and al[0] == gid:
        s["puppet"], s["posed"] = bl[0] == "true", bl[1] == "true"
        s["off"] = math.dist([float(v) for v in al[1:4]], [float(v) for v in bl[2:5]])
        if at.get("LID") == gid and s["dt"] < 0.05:
            s["lycan"] = worst_angle(joints(at.get("LJ")), joints(b.get("LJ")), LYCAN_J)
    samples.append(s)
    sz = lua("A", SNAP_PARTS).split()
    if len(sz) == 5 and all(x.isdigit() for x in sz): snaps.append([int(x) for x in sz])
    print("%.1f body %s | lycan %s puppet=%s posed=%s off=%s m worst joint %s (A's frame %.3f s from B's moment)" % (
        s["t"], "%.0f deg" % s["body"] if s["body"] is not None else "-", gid, s.get("puppet"), s.get("posed"),
        "%.2f" % s["off"] if "off" in s else "-", "%.0f deg" % s["lycan"] if s.get("lycan") is not None else "-", s["dt"]))
    if SHOTS and shots < 12:
        shots += 1
        os.makedirs(SHOTS, exist_ok=True)
        lua("B", FACE_A)
        subprocess.run([sys.executable, "-I", os.path.join(HERE, "winshot.py"), "B", os.path.join(SHOTS, "grab%d_B_%02d.png" % (grabs, shots)), "1.0"], capture_output=True)
        subprocess.run([sys.executable, "-I", os.path.join(HERE, "winshot.py"), "A", os.path.join(SHOTS, "grab%d_A_%02d.png" % (grabs, shots)), "0.5"], capture_output=True)
    time.sleep(0.25)
print(lua("A", "local r = B.god_on() return 'A god ' .. r .. ', not fighting'"))
print(lua("B", "if BOT_WALK then BOT_WALK.follow2 = true end return 'B as before (not fighting)'"))
n = len(samples)


def share(pred):
    return sum(1 for s in samples if pred(s)) / n if n else 0.0


def median(key):
    v = sorted(s[key] if s.get(key) is not None else 180.0 for s in samples)      # (no reading: as far off as can be)
    return v[len(v) // 2] if v else 180.0


# The median worst joint says whether the pose is held (single samples can be off in the grab's fastest moves; when
# A and B were read at the same instant, 68-81% were within 30 degrees over three runs); the share within 30 is shown.
body_m, lyc_m = median("body"), median("lycan")
body = share(lambda s: s.get("body") is not None and s["body"] <= 30)
there = share(lambda s: s.get("puppet") and s.get("off") is not None and s["off"] <= 1.5)
posed = share(lambda s: s.get("lycan") is not None and s["lycan"] <= 30)
print("%d grab samples" % n)
if snaps:
    big = max(snaps)
    print("A's snapshots while grabbed: %d read, %d of them over %d bytes; the biggest %d bytes = body pose %d + lycan "
          "poses %d + %d enemy lines %d (+ seq/t/end)" % (len(snaps), sum(1 for x in snaps if x[0] > SNAP_MAX), SNAP_MAX,
                                                         big[0], big[1], big[4], big[3], big[2]))
rows = [("A was grabbed (%d grabs)" % grabs, grabs >= 1),
        ("B's copy of A's body held A's pose (median worst joint %.0f deg, want <= 20; %.0f%% of samples within 30)" % (body_m, body * 100), n > 0 and body_m <= 20),
        ("B's copy of the grabbing lycan was at the grab (%.0f%%, followed and within 1.5 m; want >= 70%%)" % (there * 100), n > 0 and there >= 0.7),
        ("B's copy of the grabbing lycan held its grab pose (median worst joint %.0f deg, want <= 20; %.0f%% of samples within 30)" % (lyc_m, posed * 100), n > 0 and lyc_m <= 20)]
for name, ok in rows:
    print(("PASS " if ok else "FAIL ") + name)
print("TGV %d/%d" % (sum(1 for _, ok in rows if ok), len(rows)))
sys.exit(0 if all(ok for _, ok in rows) else 1)
