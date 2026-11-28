-- Read-only: app.HIDPad instance fields (button bitfields) and app.PadButton / app.PadButton.Value names.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local out = {}
local td = sdk.find_type_definition("app.HIDPad")
for _, f in ipairs(td:get_fields()) do
    out[#out + 1] = string.format("HIDPad field %s%s : %s", f:is_static() and "static " or "", f:get_name(),
        tostring(safe(function() return f:get_type():get_full_name() end)))
end
for _, tn in ipairs({ "app.PadButton", "app.PadButton.Value" }) do
    local bt = sdk.find_type_definition(tn)
    if bt then
        local names = {}
        for _, f in ipairs(bt:get_fields()) do
            if f:is_static() then names[#names + 1] = f:get_name() .. "=" .. tostring(safe(f.get_data, f, nil)) end
        end
        out[#out + 1] = tn .. ": " .. table.concat(names, " ")
    end
end
local hm = sdk.get_managed_singleton("app.HIDManager")
if hm then
    local htd = hm:get_type_definition()
    for _, f in ipairs(htd:get_fields()) do
        local ft = safe(function() return f:get_type():get_full_name() end) or "?"
        if ft:find("Pad") then out[#out + 1] = "HIDManager field " .. f:get_name() .. " : " .. ft end
    end
end
return table.concat(out, "\n")
