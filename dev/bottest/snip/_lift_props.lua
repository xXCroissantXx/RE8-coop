-- _lift_props.lua (dev only): every prop named like a lift's lever or switch here: its place, the objects above it, its state, whether it hangs under a lift
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene") local o = {}
for _, c in ipairs(coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))) or {}) do pcall(function()
    local go = c:call("get_GameObject") local n = go:call("get_Name") if not (n:find("ElevatorLever") or n:find("EvSwitch") or n:find("Ev_0")) then return end
    local p = go:call("get_Transform"):call("get_Position") local up, t = {}, go:call("get_Transform"):call("get_Parent")
    while t and #up < 5 do up[#up + 1] = t:call("get_GameObject"):call("get_Name") t = t:call("get_Parent") end
    o[#o + 1] = string.format("%s @%.1f,%.1f,%.1f %s < %s", n, p.x, p.y, p.z, c:call("getTreeCount") > 0 and tostring(c:call("getCurrentNodeName", 0)) or "-", table.concat(up, " < ")) end) end
table.sort(o) return table.concat(o, "\n")
