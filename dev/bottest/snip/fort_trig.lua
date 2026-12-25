-- fort_trig.lua (dev, read-only): every behaviour tree in folders matching FT_DIR (default BranchCast) that isn't an enemy: place, state, its components, its nodes' actions
local o = {}
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
for _, c in ipairs(coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree")))) do pcall(function()
    local g = c:call("get_GameObject")
    local path = tostring(g:call("get_Folder"):call("get_Path"))
    if path:find(FT_DIR or "BranchCast") and not path:find("SideAdv") then
        local p = g:call("get_Transform"):call("get_Position")
        local cs, ns = {}, {}
        for _, k in ipairs(coop8_elements(g:call("get_Components"))) do local n = k:get_type_definition():get_name() if n ~= "Transform" and n ~= "BehaviorTree" then cs[#cs + 1] = n end end
        for _, n in ipairs(c:get_tree(0):get_tree_object():get_nodes()) do local a = {} for _, x in ipairs(n:get_actions()) do a[#a + 1] = x:get_type_definition():get_name() end
            if #a > 0 then ns[#ns + 1] = n:get_name() .. ":" .. table.concat(a, "+") end end
        o[#o + 1] = string.format("%s %.1f %.1f %.1f [%s] upd=%s %s | %s | %s", path:match("[^/]+$"), p.x, p.y, p.z, tostring(c:call("getCurrentNodeName", 0)), tostring(g:call("get_UpdateSelf")), g:call("get_Name"), table.concat(cs, ","), table.concat(ns, " "):sub(1, 400))
    end
end) end
table.sort(o)
return table.concat(o, "\n")
