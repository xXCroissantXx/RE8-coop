-- t_door_twins.lua (bot test, 2026-12-22): two doors of one name in one place (Shadows of Rose's lab door has two versions, one of
-- them switched off): the mod follows the one the game runs. The rule, then every such pair loaded here.
local f = coop8_world_door_pick
if type(f) ~= "function" then return "FAIL coop8_world_door_pick missing" end
local bad = {}
for _, c in ipairs({ { nil, true, true }, { nil, false, true }, { true, false, false }, { false, true, true }, { true, true, false }, { false, false, false } }) do
    if f(c[1], c[2]) ~= c[3] then bad[#bad + 1] = "rule " .. tostring(c[1]) .. "," .. tostring(c[2]) end
end
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local by, pairs_n = {}, 0
for _, c in ipairs(coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof("app.DoorBehavior"))) or {}) do
    local go = c:call("get_GameObject") local p = go:call("get_Transform"):call("get_Position")
    local id = string.format("%s@%.1f,%.1f,%.1f", go:call("get_Name"):gsub("%s", "_"), p.x, p.y, p.z)
    by[id] = by[id] or {} table.insert(by[id], { a = c:get_address(), on = go:call("get_Update") == true })
end
for id, l in pairs(by) do
    if #l > 1 then
        pairs_n = pairs_n + 1
        local on = nil for _, x in ipairs(l) do if x.on then on = on or x.a end end
        local d = coop8_world.doors[id]
        if on and d then local got = nil for _, x in ipairs(l) do if x.a == d.a then got = x end end
            if not (got and got.on) then bad[#bad + 1] = id .. ": follows the one switched off" end end
    end
end
return (#bad == 0 and "PASS " or "FAIL ") .. pairs_n .. " pairs here" .. (#bad > 0 and " | " .. table.concat(bad, " | ") or "")
