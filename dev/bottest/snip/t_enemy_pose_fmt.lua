-- t_enemy_pose_fmt.lua (dev test, pure): the snapshot line for the pose of an enemy an event holds (a lycan's grab: its
-- layer 0 Jacked, playing the grab's own list, which the other game hasn't loaded) - out and back:
--   epc <id> <offset x y z> <hip x y z> <7 characters for each coop8_enemies_ep_joints joint's rotation>   (v0.5.6)
--   ep <id> <offset x y z> <hip x y z> <qx qy qz qw for each joint>         (before v0.5.6: still read)
-- and malformed lines refused. The compact form must leave room in one unreliable Steam packet (1200 bytes) for the
-- grabbed body's pose (~410) and the lycan's own "e" line (2026-12-01).
local fmt, parse, J = coop8_enemies_ep_line, coop8_enemies_ep_parse, coop8_enemies_ep_joints
if not (fmt and parse and J) then return "FAIL coop8_enemies_ep_line / _ep_parse / _ep_joints missing" end
if not coop8_ghost_q_pack then return "FAIL coop8_ghost_q_pack missing (coop8_ghost not loaded)" end
local out, bad = {}, 0
local function check(what, ok, detail)
    if not ok then bad = bad + 1 end
    out[#out + 1] = (ok and "ok   " or "BAD  ") .. what .. (detail and (": " .. detail) or "")
end
local has = {}
for i, n in ipairs(J) do has[n] = i end
check("joints start with the offset and the hip (their positions go too)", J[1] == "Null_Offset" and J[2] == "Hip")
check("the head, the jaw, both hands and both feet are in", has.Head and has.FACIAL_C_Jaw and has.L_Hand and has.R_Hand
    and has.L_Foot and has.R_Foot and true or false)
-- positions, then a rotation for each joint (unit quaternions, some with w < 0, one joint missing: 0 0 0 0)
local vals = { 0.0123, -0.0456, 0.0789, 0.0012, 0.9512, -0.0345 }
for i = 1, #J do
    local a = i * 0.37
    local x, y, z, w = math.sin(a) * 0.5, -math.cos(a) * 0.5, math.sin(a * 2) * 0.5, math.cos(a * 3) * 0.5
    if i == 5 then x, y, z, w = 0, 0, 0, 0 end
    local m = math.sqrt(x * x + y * y + z * z + w * w)
    if m > 0 then x, y, z, w = x / m, y / m, z / m, w / m end
    vals[#vals + 1], vals[#vals + 2], vals[#vals + 3], vals[#vals + 4] = x, y, z, w
end
local id = "c02_1_Barn_01/em1240_SpawnInfo_SecondHouseRoof_Main"
local line = fmt(id, vals)
check("starts with 'epc <id> '", line:sub(1, #id + 5) == "epc " .. id .. " ")
check("compact: under 320 characters (was ~800 written out)", #line < 320, #line .. " characters")
local gid, got = parse(line)
check("the id comes back", gid == id, tostring(gid))
local wpos, wang, missing_ok = 0, 0, false
if got and #got == #vals then
    for i = 1, 6 do wpos = math.max(wpos, math.abs(got[i] - vals[i])) end
    for k = 0, #J - 1 do
        local o = 6 + 4 * k
        local ax, ay, az, aw = vals[o + 1], vals[o + 2], vals[o + 3], vals[o + 4]
        local bx, by, bz, bw = got[o + 1], got[o + 2], got[o + 3], got[o + 4]
        if ax == 0 and ay == 0 and az == 0 and aw == 0 then
            missing_ok = bx == 0 and by == 0 and bz == 0 and bw == 0
        else
            local d = math.min(1, math.abs(ax * bx + ay * by + az * bz + aw * bw))
            wang = math.max(wang, 2 * math.deg(math.acos(d)))
        end
    end
end
check("positions come back (within 0.0006)", got ~= nil and #got == #vals and wpos <= 0.0006,
    got and (#got .. " numbers, worst " .. string.format("%.5f", wpos)) or "nil")
check("rotations come back (within 0.1 degrees)", got ~= nil and wang <= 0.1, string.format("worst %.3f", wang))
check("a missing joint comes back as 0 0 0 0 (skipped by the follower)", missing_ok)
-- the text form a friend's game before v0.5.6 sends
local parts = { "ep", id }
for i = 1, #vals do parts[#parts + 1] = string.format("%.3f", vals[i]) end
local old = table.concat(parts, " ")
local oid, ov = parse(old)
local wold = 0
if ov then for i = 1, #vals do wold = math.max(wold, math.abs((ov[i] or 1e9) - vals[i])) end end
check("the text form (before v0.5.6) still read", oid == id and ov ~= nil and #ov == #vals and wold <= 0.0006,
    ov and string.format("worst %.5f", wold) or "nil")
check("too few numbers: refused", parse("ep " .. id .. " 1 2 3") == nil)
check("not an ep line: refused", parse("e " .. id .. " " .. old:sub(#id + 5)) == nil)
check("a word that isn't a number: refused", parse((old:gsub(" [^ ]+$", " oops", 1))) == nil)
check("compact, cut short: refused", parse(line:sub(1, -2)) == nil)
check("compact, a character outside the code: refused", parse(line:sub(1, -2) .. "*") == nil)
check("compact, a position that isn't a number: refused", parse((line:gsub("^(epc %S+ )%S+", "%1oops", 1))) == nil)
return (bad == 0 and "PASS all" or ("FAIL " .. bad)) .. "\n" .. table.concat(out, "\n")
