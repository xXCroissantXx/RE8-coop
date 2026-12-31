-- _obex_do.lua (dev only): OB = nil: the states of the gate's bar that is ON; OB = "Open" / "Closed": its logic tree set to it
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene") local o = {}
for _, bt in ipairs(coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree")))) do
    local g = bt:call("get_GameObject") local p = g:call("get_Transform"):call("get_Position")
    if g:call("get_Name") == "sm80_092_Obex_00_Set" and math.abs(p.x - 8.0) < 1.2 and math.abs(p.z - 122) < 1.2 and g:call("get_Update") then
        local logic = bt:get_type_definition():get_name() == "BehaviorTree"
        if OB and logic then bt:call("setCurrentNode(System.String, System.UInt32, via.behaviortree.SetNodeInfo)", OB, 0, nil) end
        o[#o + 1] = (logic and "logic " or "motion ") .. tostring(bt:call("getCurrentNodeName", 0))
    end
end
table.sort(o) return table.concat(o, ", ")
