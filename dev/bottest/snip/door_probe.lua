-- Read-only: plain fields and zero-arg plain getters of the first two DoorBehavior and InteractItemGet objects.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local out = {}
for _, tn in ipairs({ "app.DoorBehavior", "app.InteractItemGet", "app.PropsUpdater" }) do
    local list = B.find_all(tn)
    out[#out + 1] = "== " .. tn .. " x" .. #list
    for i = 1, math.min(2, #list) do
        local c = list[i]
        local s, td = {}, c:get_type_definition()
        local depth = 0
        while td and depth < 3 and not td:get_full_name():find("^via%.") do
            for _, f in ipairs(td:get_fields()) do
                if not f:is_static() then local v = safe(f.get_data, f, c) if v ~= nil and type(v) ~= "userdata" then s[#s + 1] = f:get_name() .. "=" .. tostring(v) end end
            end
            for _, m in ipairs(td:get_methods()) do
                local n = m:get_name()
                if (n:find("^get_") or n:find("^is")) and m:get_num_params() == 0 and not m:is_static() then
                    local v = safe(m.call, m, c) if v ~= nil and type(v) ~= "userdata" then s[#s + 1] = n .. "()=" .. tostring(v) end
                end
            end
            td = td:get_parent_type() depth = depth + 1
        end
        out[#out + 1] = tostring(c:call("get_GameObject"):call("get_Name")) .. ": " .. table.concat(s, " ")
    end
end
return table.concat(out, "\n")
