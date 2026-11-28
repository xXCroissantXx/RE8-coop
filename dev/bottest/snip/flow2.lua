local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local out = {}
local m = sdk.get_managed_singleton("app.LevelFlowManager")
local d = m:get_field("ProgressiveNumberList")
local entries = d:get_field("_entries") or d:get_field("entries")
out[#out + 1] = "## numbers " .. tostring(d:call("get_Count"))
for _, e in ipairs(entries:get_elements()) do
    local k, v = e:get_field("key"), e:get_field("value")
    if k then out[#out + 1] = tostring(type(k) == "userdata" and k:call("ToString") or k) .. "\t" .. tostring(v) end
end
for _, c in ipairs(B.find_all("app.LevelFlowController")) do
    local go = c:call("get_GameObject")
    local bt = c:get_field("FSM")
    out[#out + 1] = "## " .. go:call("get_Name") .. " layers=" .. tostring(safe(bt.call, bt, "getLayerCount"))
    local layer = safe(bt.call, bt, "getLayer", 0)
    out[#out + 1] = "current=" .. tostring(safe(bt.call, bt, "getCurrentNodeName", 0)) .. " layer=" .. tostring(layer)
    local tree = layer and safe(function() return layer:get_tree_object() end)
    out[#out + 1] = "tree=" .. tostring(tree)
    if tree then
        local nodes = safe(function() return tree:get_nodes() end) or {}
        for i, n in ipairs(nodes) do
            local line = "  node " .. tostring(safe(function() return n:get_id() end)) .. " " .. tostring(safe(function() return n:get_full_name() end))
            local st = safe(function() return n:get_states() end)
            local acts = safe(function() return n:get_actions() end) or {}
            local an = {}
            for _, a in ipairs(acts) do an[#an + 1] = safe(function() return a:get_type_definition():get_full_name() end) or "?" end
            local tr = safe(function() return n:get_transitions() end) or {}
            local tn = {}
            for _, t in ipairs(tr) do tn[#tn + 1] = tostring(safe(function() return t:get_full_name() end)) end
            local conds = safe(function() return n:get_transition_conditions() end) or {}
            local cn = {}
            for _, cnd in ipairs(conds) do cn[#cn + 1] = safe(function() return cnd:get_type_definition():get_full_name() end) or "?" end
            out[#out + 1] = line .. " acts[" .. table.concat(an, ",") .. "] -> [" .. table.concat(tn, ",") .. "] if [" .. table.concat(cn, ",") .. "]"
        end
    end
end
fs.write("coop8_out.txt", table.concat(out, "\n"))
return #out
