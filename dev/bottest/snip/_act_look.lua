-- _act_look.lua (dev only): the boss's action part: the current and the asked-for action
local e = coop8_enemies.tracked[BM_ID or "c02_7_EnemySet_boss/em1310_SpawnInfo"]
local au = e.up:call("get_actionUpdater") local o = {}
local function dump(x, pre, d) local t = x:get_type_definition() while t and t:get_full_name():find("^app") do for _, f in ipairs(t:get_fields()) do if not f:is_static() then
    local ok, v = pcall(f.get_data, f, x) local n = pre .. f:get_name():gsub("[<>]", ""):gsub("k__BackingField", "")
    if type(v) == "userdata" then local ok2, tn = pcall(function() return v:get_type_definition():get_full_name() end) local sz = ok2 and select(2, pcall(function() return v:get_field("_size") end))
        o[#o + 1] = n .. ":" .. (ok2 and tn:sub(1, 70) or "?") .. (type(sz) == "number" and " size " .. sz or "") if d > 0 and ok2 and tn:find("Action") and tn:find("^app") then dump(v, n .. ".", d - 1) end
    else o[#o + 1] = n .. "=" .. tostring(v) end end end t = t:get_parent_type() end end
dump(au, "", 1)
return table.concat(o, "\n")
