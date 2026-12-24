-- _slot_kinds.lua (dev only): every item slot loaded: K <name@x,y,z> | parents | node | nodes that open the bag | states its tree names for the save (by which node) | all nodes | event? motion?
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local out = {}
for _, p in ipairs(coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof("app.ItemUseCheckParam")))) do pcall(function()
    local g = p:call("get_GameObject") local t = g:call("get_Transform") local q = t:call("get_Position")
    local path = {}
    for _ = 1, 4 do t = t:call("get_Parent") if not t then break end path[#path + 1] = t:call("get_GameObject"):call("get_Name") end
    local f = g:call("get_Folder") for _ = 1, 9 do if not f then break end local n = f:call("get_Name") if n:find("^st%d") then path[#path + 1] = "in:" .. n break end f = f:call("get_Parent") end
    local bt = g:call("getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))
    for _, c in ipairs(coop8_elements(g:call("get_Components"))) do if c:get_type_definition():get_full_name() == "via.behaviortree.BehaviorTree" then bt = c end end
    local opens, marks, all, node = {}, {}, {}, "-"
    if bt and (bt:call("getTreeCount") or 0) > 0 then
        node = bt:call("getCurrentNodeName", 0)
        for _, nd in ipairs(bt:get_tree(0):get_tree_object():get_nodes()) do
            local n = nd:get_name() all[#all + 1] = n
            for _, a in ipairs(nd:get_actions() or {}) do local tn = a:get_type_definition():get_full_name()
                if tn:find("ItemUseCheck") and opens[#opens] ~= n then opens[#opens + 1] = n end
                if tn == "app.PropsSaveStateMarkerAction" then local e = tostring(a:get_field("EndStateName")) marks[#marks + 1] = e == n and e or (e .. "<" .. n) end end
        end
    end
    local has = function(x) return g:call("getComponent(System.Type)", sdk.typeof(x)) ~= nil end
    out[#out + 1] = string.format("K %s@%.1f,%.1f,%.1f | %s | %s | %s | %s | %s |%s%s%s", g:call("get_Name"), q.x, q.y, q.z, table.concat(path, "<"), tostring(node), table.concat(opens, ","),
        table.concat(marks, ","), table.concat(all, ","), has("app.InteractEventSetParam") and " EVENT" or "", has("via.motion.MotionFsm2") and " MOTION" or "", has("app.PropsBehaviorTreeSave") and "" or " NOSAVE")
end) end
return table.concat(out, "\n")
