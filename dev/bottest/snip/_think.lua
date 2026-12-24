-- TH_ID: what an enemy's head is doing (what its AI is at, and whether anything holds it)
local e = coop8_enemies.tracked[TH_ID]
if not e then return "none" end
local th = e.up:call("get_think") local o = {}
local function add(n, f) local ok, v = pcall(f) o[#o + 1] = n .. "=" .. (ok and tostring(v) or "err") end
local function goal(x, d)
    if not x or d > 5 then return "" end
    local n = x:get_type_definition():get_full_name():gsub("app%.", "")
    local s = n
    for _, f in ipairs({ "CurrentGoal", "Current", "SubGoal", "ActiveGoal", "<CurrentGoal>k__BackingField" }) do
        local ok, g = pcall(x.get_field, x, f)
        if ok and type(g) == "userdata" then return s .. ">" .. goal(g, d + 1) end
    end
    return s
end
add("off", function() return th:get_field("IsThinkOff") end)
add("owners", function() return th:get_field("ThinkOffOwners"):call("get_Count") end)
add("forbidExt", function() return th:get_field("<isForbidExternalGoal>k__BackingField") end)
local gu = th:get_field("RootGoalUpdater")
for _, k in ipairs({ "Basic", "Interrupt" }) do
    local g = gu and gu:get_field(k)
    if g then
        for _, f in ipairs(g:get_type_definition():get_fields()) do if not f:is_static() then local ok, v = pcall(f.get_data, f, g)
            if ok then o[#o + 1] = k .. "." .. f:get_name() .. "=" .. (type(v) == "userdata" and goal(v, 0) or tostring(v)) end end end
    end
end
local st = e.up:call("get_characterCore")
for _, f in ipairs({ "isTargetBitweenTerrain", "isGlobalAttackWait", "isInColdArea", "isForbidWardOff" }) do
    add(f, function() return th:get_field("MyStatus"):call("get_" .. f) end) end
add("order", function() return th:get_field("<thinkOrder>k__BackingField"):get_type_definition():get_name() end)
add("appear", function() return th:get_field("<appearSet>k__BackingField") ~= nil end)
add("target", function() local t = th:call("get_target") return t and t:call("get_gameObject"):call("get_Name") end)
local a = e.up:call("get_actionUpdater"):get_field("CurrentAction")
add("act", function() return a:get_type_definition():get_name() .. " ended=" .. tostring(a:get_field("IsActionEnd")) end)
local p, q = e.go:call("get_Transform"):call("get_Position"), B.player():call("get_Transform"):call("get_Position")
o[#o + 1] = string.format("she %.1f %.1f %.1f me %.1f %.1f %.1f copy=%s", p.x, p.y, p.z, q.x, q.y, q.z, tostring(coop8_enemies.puppets[TH_ID] ~= nil))
return table.concat(o, " ")
