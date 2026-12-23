-- _altar_set.lua (dev only): Rose's altar: ALTAR_SET = { Case = "Init", A = "None", ... } puts its trees there
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local N, o = { Case = "Ch10_PurificationShardCase", A = "sm90_116_MaskA_00", B = "sm90_117_MaskB_00", C = "sm90_118_MaskC_00" }, {}
for k, n in pairs(N) do
    local g = ALTAR_SET[k] and sc:call("findGameObject(System.String)", n)
    if g then
        local bt = g:call("getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))
        o[#o + 1] = k .. "=" .. tostring(pcall(bt.call, bt, "setCurrentNode(System.String, System.UInt32, via.behaviortree.SetNodeInfo)", ALTAR_SET[k], 0, nil))
    end
end
if ALTAR_SET.Case == "Init" then           -- (its first press was put away once used)
    local g = sc:call("findGameObject(System.String)", "InteractNormalShard")
    if g then g:call("set_UpdateSelf", true) g:call("set_DrawSelf", true) end
end
return table.concat(o, " ")
