-- Read-only: the numeric value inside app.PadButton's static button objects (bit numbers for HIDPad's fields).
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local bt = sdk.find_type_definition("app.PadButton")
local out = {}
for _, name in ipairs({ "Decide", "Cancel", "LeftUp", "LeftDown", "LeftLeft", "LeftRight", "RightDown", "RightRight", "CenterRight" }) do
    local f = bt:get_field(name)
    local v = f and safe(f.get_data, f, nil)
    local parts = {}
    if v and type(v) == "userdata" then
        local vtd = v:get_type_definition()
        for _, vf in ipairs(vtd:get_fields()) do
            if not vf:is_static() then parts[#parts + 1] = vf:get_name() .. "=" .. tostring(safe(vf.get_data, vf, v)) end
        end
        parts[#parts + 1] = "type=" .. vtd:get_full_name()
    end
    out[#out + 1] = name .. ": " .. table.concat(parts, " ")
end
return table.concat(out, "\n")
