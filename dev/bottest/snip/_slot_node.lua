-- _slot_node.lua (dev only): the trees of the item slots whose name fits SLOT_ON put on node SLOT_NODE
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local o = {}
for _, p in ipairs(coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof("app.ItemUseCheckParam")))) do pcall(function()
    local g = p:call("get_GameObject")
    if not g:call("get_Name"):find(SLOT_ON) then return end
    local bt = g:call("getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))
    o[#o + 1] = g:call("get_Name") .. "=" .. tostring(pcall(bt.call, bt, "setCurrentNode(System.String, System.UInt32, via.behaviortree.SetNodeInfo)", SLOT_NODE, 0, nil))
end) end
return table.concat(o, " ")
