-- t_press_rules.lua (dev test): players can't walk through each other (owner 2026-12-23), and never get stuck on each other.
local bad = {}
local function want(what, got, w) if got ~= w then bad[#bad + 1] = what .. ": " .. tostring(got) .. " not " .. tostring(w) end end
local function near(what, got, w) if type(got) ~= "number" or math.abs(got - w) > 0.011 then bad[#bad + 1] = what .. ": " .. tostring(got) .. " not " .. tostring(w) end end
local P, OFF = coop8_press_push, coop8_press_off
if not P or not OFF then return "FAIL coop8_press_push / coop8_press_off missing" end
local F = { x = 0, y = 0, z = 0 }
local dt = 1 / 60
want("apart", (P({}, { x = 1, y = 0, z = 0 }, F, dt)), nil)
want("a floor above", (P({}, { x = 0.1, y = 2.5, z = 0 }, F, dt)), nil)
-- walking into them at 4 m/s: held at arm's length
local s, x, least, t = {}, 1.5, 9, 0
while t < 1.5 do x = x - 4 * dt; local dx = P(s, { x = x, y = 0, z = 0 }, F, dt); x = x + (dx or 0); least = math.min(least, x); t = t + dt end
if least < 0.5 then bad[#bad + 1] = "walked into them: " .. least end
near("held there", x, 0.6)
-- still pushing after a while (a friend standing in a doorway): through, and solid again once apart
while t < 6 do x = x - 4 * dt; local dx = P(s, { x = x, y = 0, z = 0 }, F, dt); x = x + (dx or 0); t = t + dt end
if x > -1 then bad[#bad + 1] = "stuck on a friend in a doorway: " .. x end
want("solid again", s.through == true, false)
-- both stood in one spot (a warp): eased apart, not thrown
local s2, x2, most = {}, 0.05, 0
for _ = 1, 60 do local dx = P(s2, { x = x2, y = 0, z = 0 }, F, dt) or 0; most = math.max(most, math.abs(dx) / dt); x2 = x2 + dx end
near("eased apart", x2, 0.6)
if most > 3.1 then bad[#bad + 1] = "thrown apart at " .. most .. " m/s" end
-- exactly the same spot: some way out
local s3, p3 = {}, { x = 0, y = 0, z = 0 }
for _ = 1, 90 do local dx, dz = P(s3, p3, F, dt) p3.x = p3.x + (dx or 0) p3.z = p3.z + (dz or 0) end
near("from the same spot", math.sqrt(p3.x ^ 2 + p3.z ^ 2), 0.6)
-- both players in the same spot, each game pushing its own, the other's body seen late (a load at one checkpoint; review 2026-12-23: both slid
-- off side by side, up to 17 m)
for _, off in ipairs({ 0, 0.005, 0.03 }) do for _, late in ipairs({ 0, 6, 12 }) do
    local pa, pb, sa, sb = { x = off, y = 0, z = 0 }, { x = 0, y = 0, z = 0 }, {}, {}
    local ha, hb = {}, {}
    for i = 1, 240 do
        ha[i], hb[i] = { x = pa.x, y = 0, z = pa.z }, { x = pb.x, y = 0, z = pb.z }
        local fa, fb = hb[math.max(1, i - late)], ha[math.max(1, i - late)]
        local ax, az = P(sa, pa, fa, dt, 1) local bx, bz = P(sb, pb, fb, dt, -1)
        pa.x, pa.z = pa.x + (ax or 0), pa.z + (az or 0) pb.x, pb.z = pb.x + (bx or 0), pb.z + (bz or 0)
    end
    local gap, far = math.sqrt((pa.x - pb.x) ^ 2 + (pa.z - pb.z) ^ 2), math.max(math.abs(pa.x), math.abs(pb.x), math.abs(pa.z), math.abs(pb.z))
    if gap < 0.55 or far > 1.5 then bad[#bad + 1] = string.format("same spot, %d mm, %d frames late: %.2f m apart, %.2f m gone", off * 1000, late, gap, far) end
end end
-- the friend walks into us, we stand: eased aside, not thrown
local s5, me5, fx5, fast = {}, { x = 0, y = 0, z = 0 }, 1.5, 0
for _ = 1, 40 do fx5 = fx5 - 4 * dt local dx = P(s5, me5, { x = fx5, y = 0, z = 0 }, dt) or 0 fast = math.max(fast, math.abs(dx) / dt) me5.x = me5.x + dx end
if fast > 2.1 then bad[#bad + 1] = "thrown aside by a friend walking in: " .. fast .. " m/s" end
-- in a corner (the pushes don't move us): given up, no endless shoving
local s4, n = {}, 0
for _ = 1, 600 do if P(s4, { x = 0.3, y = 0, z = 0 }, F, dt) then n = n + 1 end end
if n > 200 then bad[#bad + 1] = "shoved in a corner " .. n .. " frames" end
-- when it's off
want("plain play", OFF({ on = true }), nil)
want("switched off", OFF({ on = false }), "setting")
for _, k in ipairs({ "scene", "event", "held", "friend_scene", "friend_held", "down", "friend_down", "crouch", "friend_crouch", "prop", "riding", "friend_riding", "tight" }) do want(k, OFF({ on = true, [k] = true }), k) end
if coop8_press_off({ on = true, menu = true }) ~= "menu" then bad[#bad + 1] = "moved while a menu is open" end
return #bad == 0 and "PASS all" or ("FAIL " .. table.concat(bad, "; "))
