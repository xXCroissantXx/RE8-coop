DOOR_DO = { 1, 3232296810, true } DOOR_N = 1
-- DOOR_DO = { index, stateHash, front } optional: call ChangeStateUpdate on the nth nearest door. Lists the 8 nearest doors.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local me = B.player():call("get_Transform"):call("get_Position")
local rows = {}
for _, c in ipairs(B.find_all("app.DoorBehavior")) do
    local go = c:call("get_GameObject")
    local p = go:call("get_Transform"):call("get_Position")
    rows[#rows + 1] = { d = math.sqrt((p.x - me.x) ^ 2 + (p.y - me.y) ^ 2 + (p.z - me.z) ^ 2), c = c, go = go, p = p }
end
table.sort(rows, function(a, b) return a.d < b.d end)
local out = {}
if DOOR_DO then
    local r = rows[DOOR_DO[1]]
    local ok, err = pcall(r.c.call, r.c, DOOR_DO[4] or "ChangeStateUpdate", DOOR_DO[2], DOOR_DO[3], 0)
    out[#out + 1] = "called on #" .. DOOR_DO[1] .. " ok=" .. tostring(ok) .. " " .. tostring(err)
    DOOR_DO = nil
end
for i = 1, math.min(#rows, DOOR_N or 8) do
    local r = rows[i]
    out[#out + 1] = string.format("#%d %.1f m %s@%.1f,%.1f,%.1f state=%s prev=%s front=%s angle=%.1f dest=%.1f locked=%s n=%s", i, r.d, r.go:call("get_Name"), r.p.x, r.p.y, r.p.z,
        tostring(r.c:get_field("DoorState")), tostring(r.c:get_field("PrevDoorState")), tostring(r.c:get_field("IsOpenFront")), r.c:get_field("NowAngle"), r.c:get_field("DestAngle"),
        tostring(safe(r.c.call, r.c, "IsLocked")), tostring(r.c:get_field("InteractedNum")))
end
return table.concat(out, "\n")
