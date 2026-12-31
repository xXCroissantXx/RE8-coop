-- _doll_go.lua (dev only): sends the first mannequin off as the story does (think order AppearEnd), and says what it has
for id, e in pairs(coop8_enemies.tracked) do if id:find("/em140%d") and not e.dead and coop8_alive(e.go) then
    local th = e.up:call("get_think") local o = {}
    local h = sdk.find_type_definition("app.Em1400.Em1400ThinkOrderType"):get_field("AppearEndHash"):get_data(nil)
    if DG_SEND then local s = sdk.create_instance("app.Em1400.Em1400ThinkOrderSet") s:add_ref()
        for _, f in ipairs({ "Hash", "_Hash", "hash", "Name", "_Name" }) do pcall(function() if s:get_type_definition():get_field(f) then o[#o + 1] = "has " .. f end end) end
        local t = s:get_type_definition() while t and t:get_full_name() ~= "System.Object" do for _, f in ipairs(t:get_fields()) do if not f:is_static() then o[#o + 1] = f:get_name() .. ":" .. f:get_type():get_full_name() end end t = t:get_parent_type() end
        pcall(function() s:call(".ctor()") end) s:set_field("Hash", h) s:set_field("Name", sdk.create_managed_string("AppearEnd"))
        local ord = th:call("get_enemyOrder") o[#o + 1] = "sent " .. tostring(pcall(ord.call, ord, "setThinkOrder(app.ThinkOrderSet)", s)) end
    if DG_STATE then local H = sdk.find_type_definition("app.Em1400.Em1400ThinkStateType"):get_field(DG_STATE .. "Hash"):get_data(nil) local ord = th:call("get_enemyOrder")
        o[#o + 1] = "state sent " .. tostring(pcall(ord.call, ord, "setThinkState(System.UInt32)", H)) DG_STATE = nil end
    local a, b, c = th:call("get_appearSet"), th:call("get_thinkOrder"), th:call("get_thinkState")
    local function n(v) return v and v:get_type_definition():get_full_name() .. " " .. tostring(select(2, pcall(v.get_field, v, "Name"))) .. " h=" .. tostring(select(2, pcall(v.get_field, v, "Hash"))) or "nil" end
    local au = e.up:call("get_actionUpdater") local ca = au and au:get_field("CurrentAction")
    return id .. " appear " .. n(a) .. " | order " .. n(b) .. " | state " .. n(c) .. " | act " .. tostring(ca and ca:get_type_definition():get_name()) .. " | " .. table.concat(o, " ") end end
return "none"
