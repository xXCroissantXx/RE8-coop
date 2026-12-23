-- t_stage_stagger.lua (bot test, anywhere): the lobby's players stand staggered, not in one line (owner 2026-12-22):
-- neighbours at clearly different depths, nobody nearer than the old line (a tall one would be cut off), still evenly
-- apart as seen by the camera, each facing it. One alone stands as before.
local bad, out = 0, {}
local function check(name, ok, v) if not ok then bad = bad + 1 end out[#out + 1] = (ok and "ok   " or "FAIL ") .. name .. ": " .. tostring(v) end
local keep = coop8_stage_tune
-- a view of its own: looking along -z, no ground to find
coop8_stage_tune = { ox = 0.0, oz = 0.0, cam_yaw = 0.0, dist = 4.0, dist_more = 0.0, lateral = 0.0, lateral_more = 0.0, spacing = 1.0, dy = 0.0, rise = 0.0, sink = 0.0, ground = "^no such ground$" }
local one, yaw1 = coop8_stage_slot_pos(1, 1)
local camx, camz = one.x, one.z + 4.0                    -- (alone: 4 m ahead of the camera, in the middle)
check("alone: facing the camera", math.abs(yaw1) < 0.01, yaw1)
for n = 2, 4 do
    local d, s = {}, {}
    for i = 1, n do
        local p, yaw = coop8_stage_slot_pos(i, n)
        d[i], s[i] = camz - p.z, (p.x - camx) / (camz - p.z)
        local want = math.atan(camx - p.x, camz - p.z)
        check(n .. "/" .. i .. " faces the camera", math.abs(want - yaw) < 0.01, string.format("%.2f %.2f", want, yaw))
        check(n .. "/" .. i .. " not nearer than the old line, not lost behind", d[i] > 3.99 and d[i] < 5.2, string.format("%.2f", d[i]))
    end
    for i = 2, n do check(n .. ": " .. (i - 1) .. " and " .. i .. " at different depths", math.abs(d[i] - d[i - 1]) >= 0.4, string.format("%.2f %.2f", d[i - 1], d[i])) end
    for i = 3, n do check(n .. ": evenly apart as seen", math.abs((s[i] - s[i - 1]) - (s[2] - s[1])) < 0.005, string.format("%.3f %.3f", s[2] - s[1], s[i] - s[i - 1])) end
    if n > 2 then check(n .. ": not two flat rows", math.abs(d[3] - d[1]) >= 0.1, string.format("%.2f %.2f", d[1], d[3])) end
    check(n .. ": the front one is on the old line", math.abs(math.min(table.unpack(d)) - 4.0) < 0.01, math.min(table.unpack(d)))
end
coop8_stage_tune = keep
return (bad == 0 and "PASS all" or ("FAIL " .. bad)) .. string.char(10) .. table.concat(out, string.char(10))
