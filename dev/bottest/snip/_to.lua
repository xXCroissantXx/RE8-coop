TO2 = { "c02_1_Court/em1240_Court_E_03", nil }
-- Dev: TO2 = { id, how }: try a way to switch a lycan's AI off; report isThinkOff from think and status.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local e
if TO2 and TO2[1] then e = coop8_enemies.tracked[TO2[1]] else
    for id, x in pairs(coop8_enemies.tracked) do
        local p = x.go:call("get_Transform"):call("get_Position")
        if id:find("em1240") and p.y > -90 and not x.dc:call("get_isDead") and id ~= TO2_SKIP then e = x break end
    end
end
if not e then return "no lycan" end
local th = e.up:call("get_think")
local cfg = e.go:call("getComponent(System.Type)", sdk.typeof("app.EnemyConfigure"))
local order, status = cfg:call("get_order"), cfg:call("get_status")
local how = TO2 and TO2[2]
local r = "-"
if how == "think1" then r = tostring(pcall(th.call, th, "requestThinkOff(System.Object)", e.up))
elseif how == "think2" then r = tostring(pcall(th.call, th, "requestThinkOff(System.Object, System.Boolean)", e.up, true))
elseif how == "order1" then r = tostring(pcall(order.call, order, "requestThinkOff(System.Object)", e.up))
elseif how == "order2" then r = tostring(pcall(order.call, order, "requestThinkOff(System.Object, System.Boolean)", e.up, true))
elseif how == "on" then r = tostring(pcall(order.call, order, "requestThinkOn(System.Object)", e.up)) .. tostring(pcall(th.call, th, "requestThinkOn(System.Object)", e.up))
end
local p = e.go:call("get_Transform"):call("get_Position")
return string.format("%s how=%s call=%s | think.isThinkOff=%s status.isThinkOff=%s order.hasThinkOffRequest=%s enableThinkOffAction=%s pos %.2f %.2f %.2f",
    e.id, tostring(how), r, tostring(safe(th.call, th, "get_isThinkOff")), tostring(safe(status.call, status, "get_isThinkOff")),
    tostring(safe(order.call, order, "get_hasThinkOffRequest")), tostring(safe(order.call, order, "get_isEnableThinkOffAction")), p.x, p.y, p.z)
