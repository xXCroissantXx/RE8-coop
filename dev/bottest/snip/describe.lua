-- Read-only: for each singleton type in DESCRIBE (set by the runner), plain-valued fields, collection sizes,
-- and method signatures (accessors with a plain value show the value).
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local out = {}
for _, tn in ipairs(DESCRIBE) do
    local o = sdk.get_managed_singleton(tn)
    local td = sdk.find_type_definition(tn)
    out[#out + 1] = "== " .. tn .. (o and "" or " (no singleton)")
    if td then
        for _, f in ipairs(td:get_fields()) do
            if not f:is_static() then
                local ft = safe(function() return f:get_type():get_full_name() end) or "?"
                local v = o and safe(f.get_data, f, o)
                local s = ""
                if v ~= nil and type(v) ~= "userdata" then s = " = " .. tostring(v)
                elseif v then local n = safe(v.call, v, "get_Count") if n then s = " count=" .. tostring(n) end end
                out[#out + 1] = "  field " .. f:get_name() .. " : " .. ft:gsub("System%.Collections%.Generic%.", "") .. s
            end
        end
        for _, m in ipairs(td:get_methods()) do
            local n = m:get_name()
            if not n:find("^%.") and not n:find("^set_") then
                local sig = {}
                for _, t in ipairs(m:get_param_types() or {}) do sig[#sig + 1] = t:get_name() end
                local v = ""
                if o and (n:find("^get_") or n:find("^is")) and #sig == 0 and not m:is_static() then
                    local r = safe(m.call, m, o)
                    if r ~= nil and type(r) ~= "userdata" then v = " = " .. tostring(r) else v = nil end
                end
                if v then out[#out + 1] = "  " .. n .. "(" .. table.concat(sig, ", ") .. ")" .. v end
            end
        end
    end
end
return table.concat(out, "\n")
