-- t_door_openzero.lua (dev test): a door the friend reports "open" at angle 0 (a door whose hinge angle the game
-- doesn't keep in NowAngle, Door_Prologue 2026-11-29) opens here instead of staying shut.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local p = B.player():call("get_Transform"):call("get_Position")
local best, bd
for _, c in ipairs(B.find_all("app.DoorBehavior")) do
    local go = c:call("get_GameObject")
    local q = go:call("get_Transform"):call("get_Position")
    local d = (q.x - p.x) ^ 2 + (q.z - p.z) ^ 2
    if c:get_field("DoorState") == 474011919 and not safe(c.call, c, "IsLocked") and (not bd or d < bd) then best, bd = c, d end
end
if TEST_DOOR and coop8_world.doors[TEST_DOOR] then best = coop8_world.doors[TEST_DOOR].c end   -- a chosen door
if not best then return "FAIL no shut unlocked door here" end
local go = best:call("get_GameObject")
local q = go:call("get_Transform"):call("get_Position")
local id = string.format("%s@%.1f,%.1f,%.1f", go:call("get_Name"):gsub("%s", "_"), q.x, q.y, q.z)
for _, h in ipairs(coop8_event_handlers) do pcall(h, "door " .. id .. " 3232296810 1 0.0 0.0 0") end
local ME = { c = best, id = id, t0 = os.clock() }
TDO2 = ME
re.on_frame(function()
    if TDO2 ~= ME or TDO2.result then return end
    local st = TDO2.c:get_field("DoorState")
    if st == 887278378 then TDO2.swung = true end
    if TDO2.swung and st ~= 887278378 then          -- the angle a swing reached (see t_door_push)
        TDO2.max = math.max(TDO2.max or 0, math.abs(TDO2.c:get_field("NowAngle") or 0))
    end
    if os.clock() - TDO2.t0 < 6 then return end
    TDO2.result = ((TDO2.max or 0) > 30 and "PASS" or "FAIL") .. string.format(" %s swung to %.1f within 6 s of 'open, 0, 0' (want |angle| > 30)", TDO2.id, TDO2.max or 0)
end)
return "running: read TDO2.result after 3 s (" .. id .. ")"
