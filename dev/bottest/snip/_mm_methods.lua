-- _mm_methods.lua (dev probe): GUIMainMenu / GUIPauseMenu methods with parameter and return types; the menu data's
-- item ids. Read-only. Writes reframework/data/coop8_mm_methods.txt.
local out = {}
for _, tn in ipairs({ "app.GUIMainMenu", "app.GUIPauseMenu", "app.GUIMenuBase", "app.GUIBase" }) do
    local td = sdk.find_type_definition(tn)
    if td then
        local parent = td:get_parent_type()
        out[#out + 1] = "== " .. tn .. " : " .. tostring(parent and parent:get_full_name())
        for _, m in ipairs(td:get_methods()) do
            local ps = {}
            for _, p in ipairs(m:get_param_types() or {}) do ps[#ps + 1] = p:get_name() end
            local rt = m:get_return_type()
            out[#out + 1] = "  " .. (rt and rt:get_name() or "?") .. " " .. m:get_name() .. "(" .. table.concat(ps, ",") .. ")"
        end
    end
end
local f = io.open and nil
fs.write("coop8_mm_methods.txt", table.concat(out, "\n"))
return #out .. " lines"
