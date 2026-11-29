-- _tpsmode.lua (dev probe): where the game keeps the player's first / third person choice at the main menu. Read-only:
-- calls only getters (get_* / is* with no arguments) on the managers that mention TPS. Writes coop8_tpsmode.txt.
local out = {}
local function try(o, tn, name)
    local ok, v = pcall(function() return o:call(name) end)
    out[#out + 1] = tn .. "." .. name .. " = " .. tostring(ok and v)
end
local u = sdk.find_type_definition("app.UtilApp"):get_method("isTPSGameMode")
out[#out + 1] = "UtilApp.isTPSGameMode = " .. tostring(select(2, pcall(u.call, u, nil)))
for _, tn in ipairs({ "app.SceneTransitionManager", "app.GameRecordManager", "app.OptionManager", "app.SaveDataManager", "app.GameManager" }) do
    local o = sdk.get_managed_singleton(tn)
    local td = sdk.find_type_definition(tn)
    if o and td then
        for _, m in ipairs(td:get_methods()) do
            local n = m:get_name()
            if n:find("TPS") and (n:find("^get_") or n:find("^is")) and #(m:get_param_types() or {}) == 0 then try(o, tn, n) end
        end
        for _, f in ipairs(td:get_fields()) do
            local n = f:get_name()
            if n:find("TPS") and not f:is_static() then
                local ok, v = pcall(f.get_data, f, o)
                out[#out + 1] = tn .. "." .. n .. " (field) = " .. tostring(ok and v)
            end
        end
    elseif td then out[#out + 1] = tn .. ": no instance" end
end
fs.write("coop8_tpsmode.txt", table.concat(out, "\n"))
return table.concat(out, "\n")
