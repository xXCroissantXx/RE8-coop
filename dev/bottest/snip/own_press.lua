-- own_press.lua (dev only): trees that wait for something done in their OWN game: those with app.InteractCheckParam / ItemUseCheckParam /
-- app.TriggerCheckParam that are not a story node's (no LevelFlow above): name, place, saved or not, node, what they wait for
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local out = {}
for _, t in ipairs({ "app.InteractCheckParam", "app.ItemUseCheckParam" }) do
    for _, c in ipairs(coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof(t)))) do pcall(function()
        local g = c:call("get_GameObject") local f = g:call("get_Folder") local fp = f and f:call("get_Path") or ""
        local s = t:gsub("app%.", "") .. " " .. g:call("get_Name") .. " [" .. fp:match("[^/]*/?[^/]*$") .. "]"
        local p = g:call("get_Transform"):call("get_Position") s = s .. string.format("@%.1f,%.1f,%.1f", p.x, p.y, p.z)
        if g:call("getComponent(System.Type)", sdk.typeof("app.PropsBehaviorTreeSave")) then s = s .. " SAVED" end
        local bt = g:call("getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))
        s = s .. " node=" .. tostring(bt and bt:call("getCurrentNodeName", 0))
        local l = c:get_field("InteractObjectList")
        for i = 0, math.min(l and l:call("get_Count") or 0, 5) - 1 do local o = l:call("get_Item", i):get_field("InteractObj") s = s .. " <- " .. tostring(o and o:call("get_Name")) end
        out[#out + 1] = s
    end) end
end
table.sort(out) return #out .. "\n" .. table.concat(out, "\n")
