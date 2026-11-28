-- Dev test on one game: think-off a lycan with the game's own call, report, (TO_KILL) kill it while it is off.
local e
for id, x in pairs(coop8_enemies.tracked) do
    local p = x.go:call("get_Transform"):call("get_Position")
    if id:find("em1240") and p.y > -90 and not x.dead then e = x break end
end
if not e then return "no live lycan" end
local th = e.up:call("get_think")
if TO_STEP == 1 then th:call("requestThinkOff(System.Object)", e.up) TO_ID = e.id return "think off asked for " .. e.id end
local x = coop8_enemies.tracked[TO_ID]
if not x then return "gone: " .. tostring(TO_ID) end
local th2 = x.up:call("get_think")
local p = x.go:call("get_Transform"):call("get_Position")
if TO_STEP == 2 then return string.format("%s isThinkOff=%s at %.2f %.2f %.2f", TO_ID, tostring(th2:call("get_isThinkOff")), p.x, p.y, p.z) end
if TO_STEP == 3 then x.dc:call("addManualDamage(via.GameObject, System.Single)", B.player(), 100000.0) return "killed while off" end
