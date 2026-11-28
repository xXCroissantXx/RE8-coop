-- Dev: log every spawn-info spawn / kill request with its arguments (SP.log, SP.take()).
_G.SP = _G.SP or { log = {} }
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local function desc(a)
    local o = safe(sdk.to_managed_object, a)
    if not o then return tostring(sdk.to_int64(a)) end
    local tn = safe(function() return o:get_type_definition():get_full_name() end) or "?"
    local parts = {}
    for _, f in ipairs(safe(function() return o:get_type_definition():get_fields() end) or {}) do
        if not f:is_static() then local v = safe(f.get_data, f, o) if type(v) ~= "userdata" then parts[#parts + 1] = f:get_name() .. "=" .. tostring(v) end end
    end
    return tn .. "{" .. table.concat(parts, ",") .. "}"
end
if not SP.hooked then
    SP.hooked = true
    local td = sdk.find_type_definition("app.Spawn.SpawnInfo")
    for _, name in ipairs({ "requestSpawn", "requestKill", "requestSuspend", "requestOrder", "requestWakeup", "requestSleep", "requestCancelSuspend" }) do
        local m = td:get_method(name)
        if m then
            local n = #m:get_param_types()
            sdk.hook(m, function(args)
                local who = safe(function() return sdk.to_managed_object(args[2]):call("get_GameObject"):call("get_Name") end)
                local s = {}
                for i = 1, n do s[#s + 1] = desc(args[2 + i]) end
                SP.log[#SP.log + 1] = string.format("%.1f %s %s (%s)", os.clock(), name, tostring(who), table.concat(s, " | "))
            end, function(r) return r end)
        end
    end
end
function SP.take() local t = table.concat(SP.log, "\n") SP.log = {} return t end
local td = sdk.find_type_definition("app.Spawn.SpawnInfo")
local out = {}
for _, name in ipairs({ "requestSpawn", "requestKill", "requestOrder" }) do
    local m = td:get_method(name)
    local ps = {} for _, p in ipairs(m:get_param_types()) do ps[#ps + 1] = p:get_full_name() end
    out[#out + 1] = name .. "(" .. table.concat(ps, ", ") .. ") -> " .. m:get_return_type():get_full_name()
end
return table.concat(out, "\n")
