-- fort_obj.lua (dev, read-only): objects named FO_NAMES (",a,b,"): folder, state, nodes with their actions' and conditions' values
local o = {}
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local function vals(a, d)
    local x, td = {}, a:get_type_definition()
    while td and td:get_full_name() ~= "System.Object" and not td:get_full_name():find("^via") do
        for _, f in ipairs(td:get_fields()) do if not f:is_static() then
            local ok, v = pcall(f.get_data, f, a)
            if ok and type(v) == "userdata" then
                local tn = v.get_type_definition and v:get_type_definition():get_full_name() or "?"
                if tn == "via.GameObject" then v = v:call("get_Name")
                elseif tn == "via.GameObjectRef" then local g = select(2, pcall(v.call, v, "get_Target")) v = type(g) == "userdata" and "->" .. tostring(g:call("get_Name")) or "->nil"
                elseif tn:find("List`1") and d > 0 then local l = {} for i = 0, math.min(6, v:call("get_Count")) - 1 do local e = v:call("get_Item", i) l[#l + 1] = type(e) == "userdata" and vals(e, d - 1) or tostring(e) end v = "[" .. table.concat(l, ";") .. "]"
                elseif d > 0 and tn:find("^app") then v = vals(v, d - 1) else v = "<" .. tn:match("[^.]+$") .. ">" end
            end
            if ok and v ~= nil and v ~= "" and v ~= 0 and v ~= false then x[#x + 1] = f:get_name():gsub("<(.-)>k__BackingField", "%1") .. "=" .. tostring(v) end
        end end
        td = td:get_parent_type()
    end
    return a:get_type_definition():get_name() .. "(" .. table.concat(x, ","):sub(1, 420) .. ")"
end
for _, c in ipairs(coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree")))) do pcall(function()
    local g = c:call("get_GameObject")
    if FO_NAMES:find("," .. g:call("get_Name") .. ",", 1, true) then
        o[#o + 1] = "### " .. g:call("get_Name") .. " in " .. tostring(g:call("get_Folder"):call("get_Path")) .. " now " .. tostring(c:call("getCurrentNodeName", 0)) .. " " .. c:get_type_definition():get_name()
        for _, k in ipairs(coop8_elements(g:call("get_Components"))) do if k:get_type_definition():get_full_name():find("^app") then pcall(function() o[#o + 1] = "   . " .. vals(k, 3) end) end end
        for _, n in ipairs(c:get_tree(0):get_tree_object():get_nodes()) do
            local s = {} for _, a in ipairs(n:get_actions()) do s[#s + 1] = vals(a, 0) end
            local to = {} pcall(function() for _, k in ipairs(n:get_states()) do to[#to + 1] = k:get_name() end end)
            if #s > 0 then o[#o + 1] = "   " .. n:get_name() .. " | " .. table.concat(s, " ; "):sub(1, 300) .. " -> " .. table.concat(to, ",") end
        end
    end
end) end
return table.concat(o, "\n")
