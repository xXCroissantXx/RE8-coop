-- _altar.lua (dev only): Rose's castle's mask altar: objects named like it, with place, parents, drawn, components and tree node; ALTAR_PAT
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local o, pat = {}, ALTAR_PAT or "[Aa]lt[ae]r"
for _, t in ipairs(coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof("via.Transform")))) do pcall(function()
    local g = t:call("get_GameObject") local n = g:call("get_Name")
    if not n:find(pat) then return end
    local p, q, path = t:call("get_Position"), t, n
    for _ = 1, 4 do q = q:call("get_Parent") if not q then break end path = path .. "<" .. q:call("get_GameObject"):call("get_Name") end
    local cs = {}
    for _, c in ipairs(coop8_elements(g:call("get_Components"))) do local tn = c:get_type_definition():get_full_name()
        if tn:find("^app") or tn:find("BehaviorTree") or tn:find("Mesh$") then
            if tn == "via.behaviortree.BehaviorTree" then tn = "BT[" .. tostring(c:call("getCurrentNodeName", 0)) .. "/" .. tostring(c:call("getTreeCount")) .. "]" end
            cs[#cs + 1] = (tn:gsub("^app%.", "")) end end
    o[#o + 1] = string.format("%s @%.1f,%.1f,%.1f draw=%s upd=%s folder=%s {%s}", path, p.x, p.y, p.z, tostring(g:call("get_Draw")), tostring(g:call("get_Update")),
        tostring(g:call("get_Folder") and g:call("get_Folder"):call("get_Name")), table.concat(cs, ","))
end) end
return table.concat(o, "\n")
