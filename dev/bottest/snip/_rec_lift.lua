-- _rec_lift.lua (dev only): REC_ON = seconds: each frame the player's and the lift car's height and place (both player objects), kept only when something changed; REC_READ = true: the list
if REC_READ then REC_READ = nil return table.concat(REC_OUT or {}, "\n") end
REC_OUT, REC_T0, REC_END, REC_LAST = {}, os.clock(), os.clock() + (REC_ON or 40), nil
if not REC_HOOKED then REC_HOOKED = true
re.on_application_entry("LateUpdateBehavior", function()
    if not REC_END or os.clock() > REC_END then return end
    local ok, s = pcall(function()
        local a, b = B.player(), sdk.get_managed_singleton("app.PropsManager"):get_field("<Player>k__BackingField")
        local p, q = a:call("get_Transform"):call("get_Position"), b and b:call("get_Transform"):call("get_Position")
        local car = REC_CAR and coop8_alive(REC_CAR) and REC_CAR:call("get_Transform"):call("get_Position")
        return string.format("%.1f %.1f %.1f %s| car %s | same %s | ev %s | par %s", p.x, p.y, p.z, q and string.format("(%.1f %.1f %.1f) ", q.x, q.y, q.z) or "", car and string.format("%.1f", car.y) or "-", tostring(b and a:get_address() == b:get_address()), tostring(coop8_event_running(os.clock())), tostring(a:call("get_Transform"):call("get_Parent") and a:call("get_Transform"):call("get_Parent"):call("get_GameObject"):call("get_Name")))
    end)
    s = tostring(s) if s ~= REC_LAST and #REC_OUT < 400 then REC_LAST = s REC_OUT[#REC_OUT + 1] = string.format("%.2f %s", os.clock() - REC_T0, s) end
end) end
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
for _, c in ipairs(coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof("app.PropsElevatorControllerParam"))) or {}) do local p = c:call("get_GameObject"):call("get_Transform"):call("get_Position")
    if math.abs(p.x - REC_X) < 1 then REC_CAR = c:get_field("ElvGameObject"):add_ref() end end
return "recording"
