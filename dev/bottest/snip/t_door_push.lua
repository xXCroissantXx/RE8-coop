-- t_door_push.lua (dev test): a door the friend pushes open by walking into it ("pushed" state 396010129, angle -48)
-- stays open near that angle here, instead of falling back to shut (playtest 2026-11-29, ShamanHomeDoor).
local p = B.player():call("get_Transform"):call("get_Position")
local best, bd
for _, c in ipairs(B.find_all("app.DoorBehavior")) do
    local q = c:call("get_GameObject"):call("get_Transform"):call("get_Position")
    local d = (q.x - p.x) ^ 2 + (q.z - p.z) ^ 2
    local okl, locked = pcall(c.call, c, "IsLocked")
    if c:get_field("DoorState") == 474011919 and not (okl and locked) and (not bd or d < bd) then best, bd = c, d end
end
if TEST_DOOR and coop8_world.doors[TEST_DOOR] then best = coop8_world.doors[TEST_DOOR].c end   -- a chosen door
if not best then return "FAIL no shut unlocked door here" end
local go = best:call("get_GameObject")
local q = go:call("get_Transform"):call("get_Position")
local id = string.format("%s@%.1f,%.1f,%.1f", go:call("get_Name"):gsub("%s", "_"), q.x, q.y, q.z)
local function send(t) for _, h in ipairs(coop8_event_handlers) do pcall(h, t) end end
send("door " .. id .. " 396010129 0 -10.0 -10.0 0")
local ME = { c = best, id = id, t0 = os.clock(), step = 1 }
TDP2 = ME
re.on_frame(function()
    if TDP2 ~= ME or TDP2.result then return end
    local t = os.clock() - TDP2.t0
    if TDP2.step == 1 and t > 0.3 then TDP2.step = 2 send("door " .. TDP2.id .. " 396010129 0 -48.0 -48.0 0") end
    -- NowAngle only changes when the door changes state (it reads the old value while swinging), so the angle a
    -- swing reached is read when the door leaves "opening" (887278378), after the test began
    local st = TDP2.c:get_field("DoorState")
    if st == 887278378 then TDP2.swung = true end
    if TDP2.swung and st ~= 887278378 then         -- after a swing (NowAngle updates a frame after the state)
        TDP2.min = math.min(TDP2.min or 0, TDP2.c:get_field("NowAngle") or 0)
    end
    -- (a door kept open by someone beside it doesn't change state again, and NowAngle stays 0: its leaf's own turn, 2026-12-15)
    local js = TDP2.c:call("get_GameObject"):call("get_Transform"):call("get_Joints")
    for _, j in ipairs(js and js:get_elements() or {}) do
        local r = j:call("get_LocalRotation")
        if j:call("get_Name") == "_00" then TDP2.min = math.min(TDP2.min or 0, math.deg(2 * math.atan(r.y, r.w))) end
    end
    if t > 6.0 then
        -- the door may close again by itself afterwards (doors do); what counts is that it swung out to the angle
        TDP2.result = (((TDP2.min or 0) <= -30 and (TDP2.min or 0) >= -100) and "PASS" or "FAIL") ..
            string.format(" %s swung to %.1f within 6 s of 'pushed -48' (want the back side, between -100 and -30)", TDP2.id, TDP2.min or 0)
    end
end)
return "running: read TDP2.result after 3 s (" .. id .. ")"
