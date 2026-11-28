TREE_FLOW = "c02_1_Main"
-- Read-only: TREE_FLOW = "c02_1_Main": every node of that flow's tree with actions, transitions and their conditions.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local out = {}
local function fields(o)
    local s = {}
    local t = o:get_type_definition()
    while t and t:get_full_name() ~= "System.Object" and not t:get_full_name():find("^via%.behaviortree") do
        for _, f in ipairs(t:get_fields()) do if not f:is_static() then
            local v = safe(f.get_data, f, o)
            if type(v) == "userdata" then
                local tn = safe(function() return v:get_type_definition():get_full_name() end) or "?"
                if tn == "System.String" then v = '"' .. tostring(safe(v.call, v, "ToString")) .. '"'
                elseif tn == "System.Guid" then v = safe(v.call, v, "ToString")
                elseif tn == "via.GameObject" then v = "GO:" .. tostring(safe(v.call, v, "get_Name"))
                else local n = safe(v.call, v, "get_Count") v = tn:gsub("^app%.", "") .. (n and ("#" .. n) or "") end
            end
            if v ~= nil and v ~= false and v ~= 0 and v ~= '""' then s[#s + 1] = f:get_name():gsub("<(.-)>k__BackingField", "%1") .. "=" .. tostring(v) end end end
        t = t:get_parent_type()
    end
    return table.concat(s, " ")
end
for _, c in ipairs(B.find_all("app.LevelFlowController")) do
    local go = c:call("get_GameObject")
    if go:call("get_Name") == TREE_FLOW then
        local bt = c:get_field("FSM")
        local core = bt:get_tree(0)
        local tree = core:get_tree_object()
        out[#out + 1] = "tree " .. tostring(tree)
        for _, n in ipairs(tree:get_nodes()) do
            out[#out + 1] = "NODE " .. tostring(n:get_full_name()) .. " id=" .. tostring(n:get_id())
            for _, a in ipairs(safe(function() return n:get_actions() end) or {}) do
                out[#out + 1] = "   act " .. a:get_type_definition():get_full_name() .. " " .. fields(a) end
            local states = safe(function() return n:get_states() end) or {}
            local conds = safe(function() return n:get_transition_conditions() end) or {}
            for i, st in ipairs(states) do
                local cd = conds[i]
                out[#out + 1] = "   -> " .. tostring(safe(function() return st:get_full_name() end)) .. "  if " .. (cd and (cd:get_type_definition():get_full_name() .. " " .. fields(cd)) or "-")
            end
        end
    end
end
fs.write("coop8_out.txt", table.concat(out, "\n"))
return #out
