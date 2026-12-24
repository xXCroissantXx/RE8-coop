-- _mech_settank.lua (dev only): the game's own SetTank step (MovePositionAction, then ride)
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
for _, bt in ipairs(coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree")))) do
    local g = bt:call("get_GameObject")
    if g:call("get_Name") == "advEndOnly_SetTank" then
        g:call("set_UpdateSelf", true)
        local out = {}
        for _, nd in ipairs(bt:get_tree(0):get_tree_object():get_nodes()) do if nd:get_name() == "SetTank" then
            bt:call("setCurrentNode(System.UInt64, System.UInt32, via.behaviortree.SetNodeInfo)", nd:get_id(), 0, nil) out[#out + 1] = "set " .. tostring(nd:get_id()) end end
        return table.concat(out, " ") .. " now " .. tostring(bt:call("getCurrentNodeName", 0))
    end
end
return "no tree"
