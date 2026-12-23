-- _gotree.lua (dev only): the behaviour trees of the objects whose name matches GOT_PAT: each node with its actions, where it goes and on what condition
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local out, seen = {}, {}
local function v2s(v, d)
    if type(v) ~= "userdata" then return tostring(v) end
    local tn = safe(function() return v:get_type_definition():get_full_name() end) or "?"
    if tn == "System.String" then return tostring(safe(v.call, v, "ToString")) end
    if tn == "via.GameObject" then return "go:" .. tostring(safe(v.call, v, "get_Name")) end
    if tn == "via.GameObjectRef" then local g = safe(v.call, v, "get_Target") return "ref:" .. tostring(g and safe(g.call, g, "get_Name")) end
    local n = safe(v.call, v, "get_Count")
    if n and d < 3 then local s = {} for i = 0, math.min(n, 6) - 1 do s[#s + 1] = v2s(safe(v.call, v, "get_Item", i), d + 1) end return "[" .. table.concat(s, ";") .. "]" end
    if tn:find("^app") and d < 3 then return FIELDS(v, d + 1) end
    return tn:gsub("^app%.", "")
end
function FIELDS(o, d)
    local s, t = {}, o:get_type_definition()
    while t and t:get_full_name():find("^app") do
        for _, f in ipairs(t:get_fields()) do if not f:is_static() then local v = safe(f.get_data, f, o)
            if v ~= nil and v ~= false and v ~= 0 then local x = v2s(v, d) if x ~= "" and x ~= "ref:nil" then s[#s + 1] = f:get_name():gsub("<(.-)>k__BackingField", "%1") .. "=" .. x end end end end
        t = t:get_parent_type()
    end
    return "{" .. table.concat(s, " ") .. "}"
end
for _, bt in ipairs(coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree")))) do pcall(function()
    local n = bt:call("get_GameObject"):call("get_Name")
    if not n:find(GOT_PAT) or seen[n] then return end
    seen[n] = true
    local tree = bt:get_tree(0):get_tree_object()
    out[#out + 1] = "## " .. n .. " now=" .. tostring(bt:call("getCurrentNodeName", 0))
    for _, nd in ipairs(tree:get_nodes()) do
        local a, c = {}, {}
        for _, x in ipairs(safe(nd.get_actions, nd) or {}) do a[#a + 1] = x:get_type_definition():get_full_name():gsub("^app%.", "") .. FIELDS(x, 1) end
        local tr, cs = safe(nd.get_transitions, nd) or {}, safe(nd.get_transition_conditions, nd) or {}
        for i, x in ipairs(tr) do local k = cs[i] c[#c + 1] = tostring(safe(x.get_name, x)) .. "?" .. (k and (k:get_type_definition():get_full_name():gsub("^app%.", "") .. FIELDS(k, 1)) or "-") end
        out[#out + 1] = "  " .. tostring(nd:get_name()) .. " | " .. table.concat(a, " + ") .. " | -> " .. table.concat(c, " , ")
    end
end) end
return table.concat(out, "\n")
