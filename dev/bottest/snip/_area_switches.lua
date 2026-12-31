-- _area_switches.lua (dev only): every logic tree in the loaded chapter that waits for the player's walking in (TriggerCheck) and switches an object on or off: what it switches, where
local o = {} local s = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
for _, c in ipairs(coop8_elements(s:call("findComponents(System.Type)", sdk.typeof("app.ActivateCommonObjectParameter"))) or {}) do pcall(function()
    local g = c:call("get_GameObject") local bt = g:call("getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree")) if not bt then return end
    local trig, nodes = false, {} for _, nd in ipairs(bt:get_tree(0):get_tree_object():get_nodes()) do local a = {}
        for _, x in ipairs(nd:get_actions() or {}) do local n = x:get_type_definition():get_name() a[#a + 1] = n if n == "TriggerCheck" then trig = true end end nodes[#nodes + 1] = tostring(nd:get_name()) .. "[" .. table.concat(a, ",") .. "]" end
    if not trig then return end
    local p = g:call("get_Transform"):call("get_Position") local r = string.format("W %s %.1f,%.1f,%.1f in %s | %s |", g:call("get_Name"), p.x, p.y, p.z, tostring(g:call("get_Folder"):call("get_Path")), table.concat(nodes, " "))
    local ks = coop8_elements(g:call("get_Components")) for _, k in ipairs(ks) do if k:get_type_definition():get_full_name() == "app.ActivateCommonObjectParameter" then local l = k:get_field("param")
        for i = 0, l:call("get_Count") - 1 do local x = l:call("get_Item", i) local ok, t = pcall(function() return x:get_field("TargetObject"):call("get_Target"):call("get_Name") end) r = r .. " " .. (ok and tostring(t) or "?") .. "=" .. tostring(x:get_field("Active")) end end end
    o[#o + 1] = r end) end
table.sort(o) return #o .. "\n" .. table.concat(o, "\n")
