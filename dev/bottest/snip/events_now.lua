-- events_now.lua (dev only): the game's running events, started or only queued, by name; what our player can do; the story flows
local o, el = {}, coop8_elements
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
for _, g in ipairs(el(sc:call("findComponents(System.Type)", sdk.typeof("app.GameEventManager"))) or {}) do
    local ok, err = pcall(function()
        local l = g:get_field("_RunningEventHandleList")
        for i = 0, (l and l:call("get_Count") or 0) - 1 do
            local h, r = l:call("get_Item", i), {}
            local td = h:get_type_definition()
            while td and td:get_full_name() ~= "System.Object" do
                for _, f in ipairs(td:get_fields()) do
                    if not f:is_static() then
                        local v = f:get_data(h)
                        if type(v) == "userdata" then v = select(2, pcall(v.call, v, "ToString")) end
                        if v ~= nil and v ~= "" then r[#r + 1] = f:get_name():gsub("<(.-)>k__BackingField", "%1") .. "=" .. tostring(v):sub(1, 60) end
                    end
                end
                td = td:get_parent_type()
            end
            o[#o + 1] = "EVENT " .. table.concat(r, " ")
        end
    end)
    if not ok then o[#o + 1] = "error " .. tostring(err) end
end
local p = B.player():call("get_Transform"):call("get_Position")
o[#o + 1] = string.format("running=%s cut=%s me %.1f,%.1f,%.1f", tostring(coop8_event_running()), tostring(coop8_story_cut_now()), p.x, p.y, p.z)
for k, v in pairs(coop8_story_flows() or {}) do if tostring(v) ~= "0" then o[#o + 1] = k .. "=" .. tostring(v) end end
return table.concat(o, string.char(10))
