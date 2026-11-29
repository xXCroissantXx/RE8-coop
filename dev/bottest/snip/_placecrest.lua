-- dev only: place crest(s) PC_SLOTS (e.g. {"B","C"}) in this game's crest gate the way the game ends a placement:
-- the slot's picture progress to 1 (PropsSetProgressGimmick) and the slot's tree to RemoveItem (-> Success)
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local gate = scene:call("findGameObject(System.String)", "sm80_075_TempleGate_00_3KeyLock")
local done = {}
local ch = gate:call("get_Transform"):call("get_Child")
while ch do
    local g = ch:call("get_GameObject")
    local n = g:call("get_Name")
    for _, s in ipairs(PC_SLOTS) do
        if n:match("Relief" .. s .. "_") then
            local od = g:call("getComponent(System.Type)", sdk.typeof("app.PropsConfigure")):call("get_order")
            done[#done + 1] = s .. " picture " .. tostring(pcall(od.call, od, "PropsSetProgressGimmick", 1))
        elseif n == "CheckTemplateGate_ItemPos" .. s then
            local gc = g:call("get_Transform"):call("get_Child")
            while gc do
                local gg = gc:call("get_GameObject")
                if gg:call("get_Name") == "ItemUseCheck" then
                    local b = gg:call("getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))
                    done[#done + 1] = s .. " slot " .. tostring(pcall(b.call, b, "setCurrentNode(System.String, System.UInt32, via.behaviortree.SetNodeInfo)", "RemoveItem", 0, nil))
                end
                gc = gc:call("get_Next")
            end
        end
    end
    ch = ch:call("get_Next")
end
return table.concat(done, ", ")
