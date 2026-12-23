-- _masks.lua (dev only): Rose's castle's masks: each pickup (its spawn point: out or not, taken), the ones in the bag, the counter's and the
-- altar's states; MASK_TAKE = "A": picks that one up (the game's own forced press)
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local out = {}
for _, c in ipairs(coop8_elements(scene:call("findComponents(System.Type)", sdk.typeof("app.Spawn.SpawnInfo")))) do pcall(function()
    local n = c:call("get_GameObject"):call("get_Name")
    local k = n:match("^SpawnInfo_Mask(%u)Ch10")
    if not k then return end
    local inst = c:call("get_spawnInstance")
    if MASK_TAKE == k then
        MASK_TAKE = nil
        local got = "no pickup"
        local list = inst and inst:call("get_Transform")
        local function find(tr) while tr do local g = tr:call("get_GameObject")
            local i = g:call("getComponent(System.Type)", sdk.typeof("app.InteractItemGet"))
            if i then return i end
            local r = find(tr:call("get_Child")) if r then return r end
            tr = tr:call("get_Next") end end
        local i = inst and (inst:call("getComponent(System.Type)", sdk.typeof("app.InteractItemGet")) or find(list:call("get_Child")))
        if i then got = tostring(pcall(i.call, i, "SetForceInteract", B.player())) end
        out[#out + 1] = "took " .. k .. " " .. got
    end
    out[#out + 1] = string.format("%s spawned=%s done=%s body=%s", k, tostring(c:get_field("IsSpawned")), tostring(c:get_field("IsCompleted")), tostring(inst ~= nil))
end) end
for _, c in ipairs(coop8_elements(scene:call("findComponents(System.Type)", sdk.typeof("app.PropsBehaviorTreeSave")))) do
    local g = c:call("get_GameObject") local n = g:call("get_Name")
    if n == "MaskCounter" or n == "MaskAltarCheck" then
        out[#out + 1] = n .. "=" .. tostring(g:call("getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree")):call("getCurrentNodeName", 0))
    end
end
table.sort(out)
return table.concat(out, " | ")
