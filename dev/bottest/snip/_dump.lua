DUMP = { "app.ChapterFolderController", "app.ChapterStartRequest" } DUMP_N = 3 DUMP_NO_METHODS = nil
-- Read-only: DUMP = { type names }: for each component of the type (first 3), fields with values; methods of the type.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local out = {}
local function val(v)
    if v == nil then return "nil" end
    if type(v) ~= "userdata" then return tostring(v) end
    local n = safe(v.call, v, "get_Count")
    local tn = safe(function() return v:get_type_definition():get_full_name() end) or "?"
    if tn == "System.String" then return '"' .. tostring(safe(v.call, v, "ToString")) .. '"' end
    if n then return tn .. " count=" .. tostring(n) end
    local len = safe(function() return v:get_size() end)
    if len then return tn .. " size=" .. tostring(len) end
    return tn
end
for _, tn in ipairs(DUMP) do
    local td = sdk.find_type_definition(tn)
    local list = B.find_all(tn)
    local single = sdk.get_managed_singleton(tn)
    if #list == 0 and single then list = { single } end
    out[#out + 1] = "== " .. tn .. " x" .. #list .. (td and "" or " (no such type)")
    if td then
        for i = 1, math.min(#list, DUMP_N or 2) do
            local c = list[i]
            local go = safe(c.call, c, "get_GameObject")
            out[#out + 1] = " -- on " .. tostring(go and safe(go.call, go, "get_Name"))
            local t = td
            while t and t:get_full_name() ~= "via.Behavior" and t:get_full_name() ~= "System.Object" do
                for _, f in ipairs(t:get_fields()) do if not f:is_static() then
                    out[#out + 1] = "  " .. f:get_name() .. " : " .. (safe(function() return f:get_type():get_full_name() end) or "?") .. " = " .. val(safe(f.get_data, f, c)) end end
                t = t:get_parent_type()
            end
        end
        if not DUMP_NO_METHODS then
            local t = td
            while t and t:get_full_name() ~= "via.Behavior" and t:get_full_name() ~= "System.Object" do
                out[#out + 1] = " methods of " .. t:get_full_name()
                for _, m in ipairs(t:get_methods()) do
                    local n = m:get_name()
                    if not n:find("^set_") and not n:find("^%.") then
                        local ps = {}
                        for _, p in ipairs(m:get_param_types()) do ps[#ps + 1] = p:get_name() end
                        out[#out + 1] = "  " .. n .. "(" .. table.concat(ps, ", ") .. ") -> " .. m:get_return_type():get_name()
                    end
                end
                t = t:get_parent_type()
            end
        end
    end
end
fs.write("coop8_out.txt", table.concat(out, "\n"))
return #out
