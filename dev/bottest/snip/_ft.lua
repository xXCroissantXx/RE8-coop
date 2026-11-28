FOLDER = "c02_1_Main_1800"
-- Read-only: FOLDER = "c02_1_Main_1100": every behaviour tree in folders of that name: nodes, actions, conditions, fields.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local out = {}
local function v2s(v)
    if type(v) ~= "userdata" then return tostring(v) end
    local tn = safe(function() return v:get_type_definition():get_full_name() end) or "?"
    if tn == "System.String" then return '"' .. tostring(safe(v.call, v, "ToString")) .. '"' end
    if tn == "System.Guid" then return tostring(safe(v.call, v, "ToString")) end
    if tn == "via.GameObject" then local p = safe(function() return v:call("get_Transform"):call("get_Position") end)
        return "GO:" .. tostring(safe(v.call, v, "get_Name")) .. (p and string.format("@%.1f,%.1f,%.1f", p.x, p.y, p.z) or "") end
    if tn == "via.GameObjectRef" then local g = safe(v.call, v, "get_Target") return "REF:" .. (g and v2s(g) or "nil") end
    if tn == "via.vec3" then return string.format("(%.1f %.1f %.1f)", v.x, v.y, v.z) end
    local n = safe(v.call, v, "get_Count")
    if n and n > 0 and n <= 6 then
        local items = {}
        for i = 0, n - 1 do local it = safe(v.call, v, "get_Item", i) items[#items + 1] = it ~= nil and v2s(it) or "nil" end
        return "[" .. table.concat(items, ", ") .. "]"
    end
    return tn:gsub("^app%.", "") .. (n and ("#" .. n) or "")
end
local function fields(o, depth)
    local s = {}
    local t = o:get_type_definition()
    while t and t:get_full_name() ~= "System.Object" and not t:get_full_name():find("^via%.") do
        for _, f in ipairs(t:get_fields()) do if not f:is_static() then
            local v = safe(f.get_data, f, o)
            if v ~= nil and v ~= false and v ~= 0 then
                local txt = v2s(v)
                if txt ~= '""' and txt ~= "REF:nil" then s[#s + 1] = f:get_name():gsub("<(.-)>k__BackingField", "%1") .. "=" .. txt end
            end end end
        t = t:get_parent_type()
    end
    return table.concat(s, " ")
end
for _, bt in ipairs(B.find_all("via.behaviortree.BehaviorTree")) do
    local go = bt:call("get_GameObject")
    local f = safe(go.call, go, "get_Folder")
    local path = f and safe(f.call, f, "get_Path") or ""
    if path:find(FOLDER .. "$") or path:find(FOLDER .. "/") then
        out[#out + 1] = "TREE " .. go:call("get_Name") .. "  [" .. path:gsub(".*ChapterTPS/", "") .. "] node=" .. tostring(safe(bt.call, bt, "getCurrentNodeName", 0))
        local tree = safe(function() return bt:get_tree(0):get_tree_object() end)
        for _, n in ipairs(tree and tree:get_nodes() or {}) do
            out[#out + 1] = "  NODE " .. tostring(n:get_full_name())
            local acts = safe(function() return n:get_actions() end) or {}
            if #acts == 0 then acts = safe(function() return n:get_unloaded_actions() end) or {} end
            for _, a in ipairs(acts) do out[#out + 1] = "     act " .. a:get_type_definition():get_full_name() .. " " .. fields(a) end
            local states = safe(function() return n:get_states() end) or {}
            local conds = safe(function() return n:get_transition_conditions() end) or {}
            for i, st in ipairs(states) do
                local cd = conds[i]
                out[#out + 1] = "     -> " .. tostring(safe(function() return st:get_full_name() end)) .. "  if " .. (cd and (cd:get_type_definition():get_full_name() .. " " .. fields(cd)) or "-")
            end
        end
        -- parameter components on the same object (the tree's actions read these)
        for _, c in ipairs(safe(function() return go:call("get_Components"):get_elements() end) or {}) do
            local tn = c:get_type_definition():get_full_name()
            if tn:find("^app%.") then out[#out + 1] = "  COMP " .. tn .. " " .. fields(c) end
        end
    end
end
fs.write("coop8_out.txt", table.concat(out, "\n"))
return #out
