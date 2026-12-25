-- fort_gate.lua (dev, read-only): the fort's two levers and its gate: each part's state and place here
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local o = {}
for _, c in ipairs(coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree")))) do
    local g = c:call("get_GameObject")
    local n = g:call("get_Name")
    if n:find("sm80_354_Lever") or n:find("CastleDoorShutter") or n:find("^Fsm_Gear") or n:find("st02_CastleDoor") or n:find("sm80_300_Shutter") then
        local p = g:call("get_Transform"):call("get_Position")
        o[#o + 1] = string.format("%s@%.1f,%.1f,%.1f %s", n, p.x, p.y, p.z, tostring(c:call("getCurrentNodeName", 0)))
    end
end
table.sort(o)
return table.concat(o, "\n")
