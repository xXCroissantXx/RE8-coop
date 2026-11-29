-- _pauseopen.lua (dev probe): methods that could open the pause menu without a key.
local out = {}
for _, tn in ipairs({ "app.GUIManager", "app.GUIPauseMenu", "app.PauseManager", "app.GameManager", "app.GUIGameMain", "app.GUIMaster" }) do
    local td = sdk.find_type_definition(tn)
    if td then
        local ms = {}
        for _, m in ipairs(td:get_methods()) do
            local n = m:get_name()
            if n:lower():find("pause") or n:lower():find("open") or n:lower():find("focus") then
                local ps = {}
                for _, p in ipairs(m:get_param_types() or {}) do ps[#ps + 1] = p:get_name() end
                ms[#ms + 1] = n .. "(" .. table.concat(ps, ",") .. ")"
            end
        end
        out[#out + 1] = tn .. ": " .. table.concat(ms, " ")
    else out[#out + 1] = tn .. ": (no type)" end
end
out[#out + 1] = "unpause harness: " .. tostring(bot and bot.unpause and bot.unpause.on) .. " closed=" .. tostring(bot and bot.unpause and bot.unpause.closed)
fs.write("coop8_pauseopen.txt", table.concat(out, "\n"))
return table.concat(out, "\n")
