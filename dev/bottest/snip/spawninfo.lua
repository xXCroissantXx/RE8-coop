local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local out = {}
local function val(v)
    if v == nil then return "nil" end
    if type(v) ~= "userdata" then return tostring(v) end
    local tn = safe(function() return v:get_type_definition():get_full_name() end) or "?"
    if tn == "System.String" then return '"' .. tostring(safe(v.call, v, "ToString")) .. '"' end
    if tn == "System.Guid" then return tostring(safe(v.call, v, "ToString")) end
    if tn == "via.vec3" then return string.format("(%.2f %.2f %.2f)", v.x, v.y, v.z) end
    if tn == "via.GameObject" then return "GO:" .. tostring(safe(v.call, v, "get_Name")) end
    local n = safe(v.call, v, "get_Count")
    if n then return tn .. " count=" .. tostring(n) end
    return tn
end
local h = B.find_all("app.ItemSpawnInfoHolder")[1]
local l = h:get_field("ItemSpawnInfoList")
local n = l:call("get_Count")
local first = l:call("get_Item", 0)
local td = first:get_type_definition()
out[#out + 1] = "type " .. td:get_full_name() .. " n=" .. n
local t = td
while t and t:get_full_name() ~= "System.Object" do
    out[#out + 1] = " methods of " .. t:get_full_name()
    for _, m in ipairs(t:get_methods()) do local ps = {} for _, p in ipairs(m:get_param_types()) do ps[#ps + 1] = p:get_name() end
        if not m:get_name():find("^set_") then out[#out + 1] = "  " .. m:get_name() .. "(" .. table.concat(ps, ", ") .. ") -> " .. m:get_return_type():get_name() end end
    t = t:get_parent_type()
end
for i = 0, math.min(n - 1, (SPAWN_N or 3) - 1) do
    local o = l:call("get_Item", i)
    out[#out + 1] = "-- #" .. i
    local t = o:get_type_definition()
    while t and t:get_full_name() ~= "System.Object" do
        for _, f in ipairs(t:get_fields()) do if not f:is_static() then
            out[#out + 1] = "  " .. f:get_name() .. " : " .. (safe(function() return f:get_type():get_full_name() end) or "?") .. " = " .. val(safe(f.get_data, f, o)) end end
        t = t:get_parent_type()
    end
end
fs.write("coop8_out.txt", table.concat(out, "\n"))
return #out
