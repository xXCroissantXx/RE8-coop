-- _lever_tree.lua (dev only): each tree of the lift's levers: its states with their actions' types and where they lead
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene") local o, had = {}, {}
for _, c in ipairs(coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))) or {}) do pcall(function()
    local go = c:call("get_GameObject") if not go:call("get_Name"):find("ElevatorLever") or had[c:call("getTreeCount") .. tostring(c:call("getCurrentNodeName", 0))] then return end had[c:call("getTreeCount") .. tostring(c:call("getCurrentNodeName", 0))] = true
    o[#o + 1] = "TREE " .. go:call("get_Name") .. " at " .. tostring(c:call("getCurrentNodeName", 0))
    for _, nd in ipairs(c:get_tree(0):get_tree_object():get_nodes()) do local a = {} for _, x in ipairs(nd:get_actions() or {}) do a[#a + 1] = x:get_type_definition():get_name() end o[#o + 1] = "  " .. tostring(nd:get_name()) .. " [" .. table.concat(a, ",") .. "] ways on " .. #nd:get_states() end end) end
return table.concat(o, "\n")
