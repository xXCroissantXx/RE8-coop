-- _goals.lua (dev only): Heisenberg's think: the goals of both goal updaters, their state, and the fields of the goal that is on
local e = coop8_enemies.tracked[BM_ID or "c02_7_EnemySet_boss/em1310_SpawnInfo"] if not e then return "none" end
local th = e.up:call("get_think") local o = {}
local function f(x, n) local ok, v = pcall(x.get_field, x, n) if ok then return v end end
local function name(v) local ok, t = pcall(function() return v:get_type_definition():get_full_name() end) return ok and t or tostring(v) end
local function plain(x, pre)
    local t, r = x:get_type_definition(), {}
    while t and t:get_full_name() ~= "System.Object" do
        for _, d in ipairs(t:get_fields()) do
            if not d:is_static() then
                local ok, v = pcall(d.get_data, d, x)
                r[#r + 1] = d:get_name():gsub("<(.-)>k__BackingField", "%1") .. "=" .. ((type(v) == "userdata") and name(v) or tostring(v))
            end
        end
        t = t:get_parent_type()
    end
    o[#o + 1] = pre .. " " .. name(x) .. " { " .. table.concat(r, ", ") .. " }"
end
local function walk(gu, pre, deep)
    if not gu or deep > 5 then return end
    for _, k in ipairs({ "Interrupt", "Basic" }) do
        local ar = f(gu, k)
        local goals = ar and f(ar, "Goals")
        local n = goals and goals:call("get_Count") or 0
        if n > 0 then
            local i = f(ar, "CurrentGoalIndex")
            o[#o + 1] = pre .. k .. " index=" .. tostring(i) .. " goals=" .. n
            for j = 0, n - 1 do
                local g = goals:call("get_Item", j)
                if j == i then plain(g, pre .. " *" .. j) walk(f(g, "SubGoalUpdater"), pre .. "    ", deep + 1) else o[#o + 1] = pre .. "  " .. j .. " " .. name(g) end
            end
        end
    end
end
for _, u in ipairs({ "RootGoalUpdater", "GoalUpdater" }) do o[#o + 1] = u walk(f(th, u), " ", 0) end
return table.concat(o, string.char(10))
