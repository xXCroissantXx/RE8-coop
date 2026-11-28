local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local go = B.player()
local up = go:call("getComponent(System.Type)", sdk.typeof("app.PlayerUpdaterPl1001"))
local st = up:call("get_playerstatus")
local out = { st:get_type_definition():get_full_name() }
local t = st:get_type_definition()
while t and t:get_full_name() ~= "System.Object" do
    for _, f in ipairs(t:get_fields()) do if not f:is_static() then
        local v = safe(f.get_data, f, st)
        local n = f:get_name()
        if n:lower():find("vital") or n:lower():find("health") or n:lower():find("hp") or n:lower():find("hitpoint") or n:lower():find("invin") or n:lower():find("damage") or n:lower():find("dead") or n:lower():find("muteki") then
            out[#out + 1] = "F " .. n .. " : " .. tostring(safe(function() return f:get_type():get_full_name() end)) .. " = " .. tostring(type(v) == "userdata" and safe(function() return v:get_type_definition():get_full_name() end) or v) end end end
    for _, m in ipairs(t:get_methods()) do local n = m:get_name():lower()
        if n:find("vital") or n:find("damage") or n:find("health") or n:find("hitpoint") or n:find("invin") or n:find("nodamage") or n:find("dead") or n:find("muteki") or n:find("recover") then
            local ps = {} for _, p in ipairs(m:get_param_types()) do ps[#ps + 1] = p:get_name() end
            out[#out + 1] = "M " .. m:get_name() .. "(" .. table.concat(ps, ",") .. ") -> " .. m:get_return_type():get_name() end end
    t = t:get_parent_type()
end
return table.concat(out, "\n")
