-- t_enemy_pose_fmt.lua (dev test, pure): the "ep" snapshot line - the pose of an enemy an event holds (a lycan's
-- grab: its layer 0 Jacked, playing the grab's own list, which the other game hasn't loaded) - out and back:
--   ep <id> <offset x y z> <hip x y z> <qx qy qz qw for each coop8_enemies_ep_joints joint>
-- and malformed lines refused.
local fmt, parse, J = coop8_enemies_ep_line, coop8_enemies_ep_parse, coop8_enemies_ep_joints
if not (fmt and parse and J) then return "FAIL coop8_enemies_ep_line / _ep_parse / _ep_joints missing" end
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
local vals = { 0.0123, -0.0456, 0.0789, 0.0012, 0.9512, -0.0345 }
for i = 1, #J do
    local a = i * 0.37
    vals[#vals + 1] = math.sin(a) * 0.5
    vals[#vals + 1] = -math.cos(a) * 0.5
    vals[#vals + 1] = math.sin(a * 2) * 0.5
    vals[#vals + 1] = math.cos(a * 3) * 0.5
end
local id = "c02_1_Barn_01/em1240_SpawnInfo_SecondHouseRoof_Main"
local line = fmt(id, vals)
check("starts with 'ep <id> '", line:sub(1, #id + 4) == "ep " .. id .. " ")
check("fits the snapshot (under 1000 characters)", #line < 1000, #line .. " characters")
local gid, got = parse(line)
check("the id comes back", gid == id, tostring(gid))
local worst = 0
if got then for i = 1, #vals do worst = math.max(worst, math.abs((got[i] or 1e9) - vals[i])) end end
check("every number comes back (within 0.0006)", got ~= nil and #got == #vals and worst <= 0.0006,
    got and (#got .. " numbers, worst " .. string.format("%.5f", worst)) or "nil")
check("too few numbers: refused", parse("ep " .. id .. " 1 2 3") == nil)
check("not an ep line: refused", parse("e " .. id .. " " .. line:sub(#id + 5)) == nil)
check("a word that isn't a number: refused", parse((line:gsub(" [^ ]+$", " oops", 1))) == nil)
return (bad == 0 and "PASS all" or ("FAIL " .. bad)) .. "\n" .. table.concat(out, "\n")
