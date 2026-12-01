-- t_pose_interp.lua (dev test, pure): the streamed poses (the friend's body: "pose" lines; a held enemy: "ep" lines)
-- are blended between the two around the moment drawn, instead of stepping 15 times a second (owner 2026-12-01: "the
-- animations for the other person being grabbed appear jittery").
--   coop8_pose_push(buf, t, v, max)   keeps { t, v } newest last (max entries); an older time is dropped, a time far
--                                      back (the friend's game restarted) starts the list over
--   coop8_pose_at(buf, rt, npos)      the values at rt: npos positions blended, then quaternions blended the short way
--                                      round and normalised; ends held; a joint sent as 0 0 0 0 (missing) stays 0 0 0 0
local push, at = coop8_pose_push, coop8_pose_at
if not (push and at) then return "FAIL coop8_pose_push / coop8_pose_at missing" end
local out, bad = {}, 0
local function check(what, ok, detail)
    if not ok then bad = bad + 1 end
    out[#out + 1] = (ok and "ok   " or "BAD  ") .. what .. (detail and (": " .. detail) or "")
end
local function near(a, b) return math.abs(a - b) < 1e-4 end
local s = math.sin(math.rad(30))          -- a 60 degree turn about X: (sin 30, 0, 0, cos 30)
local c = math.cos(math.rad(30))
local buf = {}
push(buf, 10.0, { 0, 1, 0,  0, 0, 0, 1,  0, 0, 0, 0 }, 6)
push(buf, 10.1, { 1, 1, 2,  s, 0, 0, c,  0, 0, 0, 0 }, 6)
local v = at(buf, 10.05, 3)
check("positions blended halfway", v and near(v[1], 0.5) and near(v[2], 1) and near(v[3], 1.0), v and string.format("%.3f %.3f %.3f", v[1], v[2], v[3]))
local h = math.rad(15)
check("rotation blended halfway (30 degrees about X)", v and near(math.abs(v[4]), math.sin(h)) and near(math.abs(v[7]), math.cos(h)),
    v and string.format("%.4f %.4f %.4f %.4f", v[4], v[5], v[6], v[7]))
check("missing joint stays 0 0 0 0", v and v[8] == 0 and v[9] == 0 and v[10] == 0 and v[11] == 0)
v = at(buf, 9.0, 3)
check("before the first: the first", v and v[1] == 0 and v[7] == 1)
v = at(buf, 11.0, 3)
check("after the last: the last", v and v[1] == 1 and near(v[4], s))
-- the short way round: -q is the same turn as q
local b2 = {}
push(b2, 1.0, { 0, 0, 0,  0, 0, 0, 1 }, 6)
push(b2, 1.1, { 0, 0, 0,  -s, 0, 0, -c }, 6)
v = at(b2, 1.05, 3)
check("q and -q blend the short way (15 degrees, not 165)", v and near(math.abs(v[7]), math.cos(h)), v and string.format("w %.4f", v[7]))
-- push rules
local b3 = {}
for i = 1, 9 do push(b3, i * 0.1, { i }, 6) end
check("at most max entries, the newest kept", #b3 == 6 and b3[1].v[1] == 4 and b3[6].v[1] == 9, #b3 .. " entries")
push(b3, 0.85, { 99 }, 6)
check("an older time is dropped", #b3 == 6 and b3[6].v[1] == 9)
push(b3, -5.0, { 7 }, 6)
check("a time far back starts over (the friend restarted)", #b3 == 1 and b3[1].v[1] == 7, #b3 .. " entries")
check("an empty list: nil", at({}, 1.0, 3) == nil)
return (bad == 0 and "PASS all" or ("FAIL " .. bad)) .. "\n" .. table.concat(out, "\n")
