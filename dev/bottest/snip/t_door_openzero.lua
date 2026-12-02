-- t_door_openzero.lua (dev test): a door the friend reports "open" at angle 0 (a door whose hinge angle the game
-- doesn't keep in NowAngle, Door_Prologue 2026-11-29) opens here instead of staying shut.
-- The swing is read from the door's leaf (its "_00" joint, degrees from shut), not NowAngle: NowAngle holds the last
-- swing's end until the next one ends (bot B 2026-12-02: -90 while shut, 0 while opening, 90 while closing). And the
-- door is one that is in use here: a one-way bolted door (sm81_051_..._DoorOneWayLock_1Way@38.9,-37.7,120.2) has a twin
-- at the same spot (..._Door_Dynamic) that the game doesn't use at that point of the story; a request only flips its
-- state, its leaf never moves (the "far door" failure of 2026-12-02: picked when the doors by the house were open).
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local p = B.player():call("get_Transform"):call("get_Position")
local spots = {}                                   -- "@x,y,z" -> how many doors there
for id in pairs(coop8_world.doors) do local at = id:match("(@.*)$") if at then spots[at] = (spots[at] or 0) + 1 end end
local best, bd
for id, d in pairs(coop8_world.doors) do
    local c = d.c
    local q = c:call("get_GameObject"):call("get_Transform"):call("get_Position")
    local dist = (q.x - p.x) ^ 2 + (q.z - p.z) ^ 2
    if c:get_field("DoorState") == 474011919 and not safe(c.call, c, "IsLocked") and spots[id:match("(@.*)$") or ""] == 1
        and (not bd or dist < bd) then best, bd = c, dist end
end
if TEST_DOOR and coop8_world.doors[TEST_DOOR] then best = coop8_world.doors[TEST_DOOR].c end   -- a chosen door
if not best then return "FAIL no shut unlocked door here" end
local go = best:call("get_GameObject")
local q = go:call("get_Transform"):call("get_Position")
local id = string.format("%s@%.1f,%.1f,%.1f", go:call("get_Name"):gsub("%s", "_"), q.x, q.y, q.z)
local leaf
for _, j in ipairs(go:call("get_Transform"):call("get_Joints"):get_elements()) do if j:call("get_Name") == "_00" then leaf = j end end
if not leaf then return "FAIL " .. id .. " has no _00 joint (its leaf)" end
for _, h in ipairs(coop8_event_handlers) do pcall(h, "door " .. id .. " 3232296810 1 0.0 0.0 0") end
local ME = { c = best, id = id, leaf = leaf, t0 = os.clock(), max = 0 }
TDO2 = ME
re.on_frame(function()
    if TDO2 ~= ME or TDO2.result then return end
    local r = safe(ME.leaf.call, ME.leaf, "get_LocalRotation")
    if r then ME.max = math.max(ME.max, math.deg(2 * math.acos(math.min(1, math.abs(r.w))))) end
    if os.clock() - TDO2.t0 < 6 then return end
    TDO2.result = (ME.max > 30 and "PASS" or "FAIL") .. string.format(" %s's leaf swung to %.1f degrees within 6 s of 'open, 0, 0' (want > 30)", TDO2.id, ME.max)
end)
return "running: read TDO2.result after 6 s (" .. id .. ")"
