-- The plain values of the game's scene-change and save managers: what a copy that never reached the main menu is
-- waiting for (2026-12-16: once in ~75 trips; the next request brought the menu up in 2 s). Read-only.
local out = {}
for _, name in ipairs({ "app.SceneTransitionManager", "app.SaveLoadFlowManager" }) do
    local o = sdk.get_managed_singleton(name)
    out[#out + 1] = "|| " .. name
    for _, f in ipairs(o and o:get_type_definition():get_fields() or {}) do
        local ok, v = pcall(f.get_data, f, o)
        if not f:is_static() and ok and (type(v) == "number" or type(v) == "boolean" or type(v) == "string") then out[#out + 1] = f:get_name() .. "=" .. tostring(v) end
    end
end
out[#out + 1] = "|| in play " .. tostring(coop8_in_play()) .. " cutscene " .. tostring(coop8_cutscene_running and coop8_cutscene_running(os.clock()))
return table.concat(out, " ")
