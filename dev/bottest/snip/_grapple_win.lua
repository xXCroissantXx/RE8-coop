-- _grapple_win.lua (dev only): a paired scene (GS_NAME, default c32e390) waits for the player's shot: the part it is in is told it landed
-- (the tree's own variable, as the game's updateResist sets it; no gun is fired)
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
for _, c in ipairs(coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree")))) do
    if c:call("get_GameObject"):call("get_Name") == (GS_NAME or "c32e390") then
        local now, did = c:call("getCurrentNodeName", 0), "nothing to do"
        if now == nil or now == "" then return "not running" end
        if GW_LAST then     -- (its last part at once: the game clears the variable every frame)
            return now .. " -> " .. GW_LAST .. " " .. tostring(pcall(c.call, c, "setCurrentNode(System.String, System.UInt32, via.behaviortree.SetNodeInfo)", GW_LAST, 0, nil))
        end
        for _, n in ipairs(c:get_tree(0):get_tree_object():get_nodes()) do if n:get_full_name() == now then
            for _, a in ipairs(n:get_actions()) do
                local l = a:get_field("ResistParamList")
                for i = 0, (l and l:call("get_Count") or 0) - 1 do
                    local v = l:call("get_Item", i):get_field("<variable>k__BackingField")
                    if v then did = tostring(pcall(v.call, v, "set_Bool", true)) .. " " .. tostring(l:call("get_Item", i):get_field("Name")) .. "=" .. tostring(select(2, pcall(v.call, v, "get_Bool"))) break end
                end
            end
        end end
        return now .. ": " .. did
    end
end
return "no such scene here"
