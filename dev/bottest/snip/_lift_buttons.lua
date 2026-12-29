-- _lift_buttons.lua (dev only): every lift's inner buttons: which object is pressed, is it drawn / updated / enabled, what its interact component says
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene") local o = {}
for _, c in ipairs(coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof("app.PropsElevatorControllerParam"))) or {}) do
    local p = c:call("get_GameObject"):call("get_Transform"):call("get_Position") o[#o + 1] = string.format("LIFT %.1f %.1f %.1f", p.x, p.y, p.z)
    for _, d in ipairs(coop8_elements(c:get_field("PropsElevatorDestRefUnitList"))) do for _, w in ipairs({ "Inner", "Outer" }) do pcall(function()
        local g = d:get_field(w .. "SwitchInteractGameObject") local l = g:call("getComponent(System.Type)", sdk.typeof("app.InteractCheckParam")):get_field("InteractObjectList")
        for i = 0, l:call("get_Count") - 1 do local ob = l:call("get_Item", i):get_field("InteractObj") local q = ob:call("get_Transform"):call("get_Position") local ks = {}
            for _, k in ipairs(coop8_elements(ob:call("get_Components"))) do local n = k:get_type_definition():get_full_name() if n:find("Interact") then
                local f = {} for _, x in ipairs({ "get_Enabled", "get_IsInteractEnable", "get_isEnable", "isInteractable" }) do if k:get_type_definition():get_method(x) then local ok, v = pcall(k.call, k, x) f[#f + 1] = x .. "=" .. tostring(ok and v) end end
                ks[#ks + 1] = n .. "(" .. table.concat(f, ",") .. ")" end end
            o[#o + 1] = string.format("  %s %s %s draw %s update %s at %.2f %.2f %.2f %s", tostring(d:get_field("DestFsmName")), w, ob:call("get_Name"), tostring(ob:call("get_DrawSelf")), tostring(ob:call("get_UpdateSelf")), q.x, q.y, q.z, table.concat(ks, " "))
        end end) end end
end
return table.concat(o, "\n")
