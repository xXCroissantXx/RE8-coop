-- t_enemy_confirm.lua (dev test, one frame): between two scans of the scene (0.1 s) an enemy we know is only asked for itself:
-- its spawn point is still there, holds the same body, and the body is there. Anything else is dropped, and nothing is called
-- on it (the SAFETY RULE). 2026-12-23: the scan ran every frame in a fight, half of the mod's 4.5 ms.
local E = coop8_enemies
if not (E and E.confirm) then return "FAIL t_enemy_confirm: no coop8_enemies.confirm" end
local calls = {}
local function obj(name, a, answers)
    local o = { a = a }
    function o:get_address() return self.a end
    function o:call(m, ...)
        calls[#calls + 1] = name .. "." .. m
        local v = answers[m]
        if v == nil then error(name .. " asked for " .. m) end
        return v
    end
    return o
end
local function enemy(id, valid_point, inst, a)
    local body = obj(id .. " body", a, {})
    return { id = id, info = obj(id .. " point", a + 1, { get_Valid = valid_point, get_spawnInstance = inst or false }), go = body, up = body, dc = body, addr = a, t0 = 0 }
end
local good = obj("good now", 100, { get_Valid = true })
local T = {
    ["t/good"] = enemy("good", true, good, 100),
    ["t/point_gone"] = enemy("point_gone", false, obj("x", 200, { get_Valid = true }), 200),
    ["t/other_body"] = enemy("other_body", true, obj("other", 301, { get_Valid = true }), 300),
    ["t/no_body"] = enemy("no_body", true, nil, 400),
    ["t/body_gone"] = enemy("body_gone", true, obj("dead now", 500, { get_Valid = false }), 500),
}
if not E.validate(os.clock()) then return "SKIP t_enemy_confirm: the scene can't be read now" end
local real, pups, left = E.tracked, E.puppets, E.left_off
local n0 = E.scans
E.tracked, E.puppets, E.left_off = T, {}, {}
local ok, r = pcall(E.confirm, os.clock(), true)          -- (true: not on this frame's scan)
local scans = E.scans - n0
local kept = {}
for id in pairs(T) do kept[#kept + 1] = id:sub(3) end
table.sort(kept)
E.tracked, E.puppets, E.left_off = real, pups, left
-- (review 2026-12-23) confirmed before the drawing of one frame, asked at the end of the next with nothing in between (no copies out,
-- or a scene change begins: the callback stops early), under 6 ms later: one gone since then was kept, and called
local function wait(s) local t = os.clock() while os.clock() - t < s do end end
local late = "no E.frame_new"
if E.frame_new then
    late = nil
    local says = { get_Valid = true }
    local two = enemy("two", true, obj("two now", 700, says), 700)
    if E.validate(os.clock()) then
        E.tracked, E.puppets, E.left_off = { ["t/two"] = two }, {}, {}
        wait(0.0025)
        pcall(E.confirm, os.clock(), true)
        E.frame_held()
        says.get_Valid = false
        wait(0.0025)
        E.frame_new()
        pcall(E.confirm, os.clock())
        if E.tracked["t/two"] then late = "a new frame went by the last one's check" end
        E.tracked, E.puppets, E.left_off = real, pups, left
    end
end
local bad = { late }
if not ok then bad[#bad + 1] = "error " .. tostring(r) end
if r ~= true then bad[#bad + 1] = "said " .. tostring(r) end
if table.concat(kept, ",") ~= "good" then bad[#bad + 1] = "kept " .. table.concat(kept, ",") end
if scans ~= 0 then bad[#bad + 1] = "scanned the scene" end
for _, c in ipairs(calls) do if c:find(" body.", 1, true) then bad[#bad + 1] = "called " .. c end end
if #bad > 0 then return "FAIL t_enemy_confirm: " .. table.concat(bad, "; ") end
return "PASS t_enemy_confirm: four kinds of gone dropped, the good one kept, no scan"
