-- spawn_trace2.lua (dev only, observe-only hooks): every call on app.Spawn.SpawnInfo / EnemySpawnInfo methods
-- that change state (request*, set*, on*, select*, check*, cancel*), for spawn points whose name matches ST.match
-- (a Lua pattern; "" = all), with the state hash and the failed flag before the call. ST.take() returns the log.
ST = ST or { log = {}, match = "" }
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local function arg_s(a)
    local o = safe(sdk.to_managed_object, a)
    if not o then return tostring(sdk.to_int64(a) & 0xFFFFFFFF) end
    local tn = safe(function() return o:get_type_definition():get_name() end) or "?"
    return "<" .. tn .. ">"
end
if not ST.hooked then
    ST.hooked = true
    for _, tn in ipairs({ "app.Spawn.SpawnInfo", "app.Spawn.EnemySpawnInfo" }) do
        local td = sdk.find_type_definition(tn)
        for _, m in ipairs(td:get_methods()) do
            local n = m:get_name()
            if not m:is_static() and (n:find("^request") or n:find("^set") or n:find("^on") or n:find("^select")
                or n:find("^cancel") or n:find("^check") or n:find("^complete") or n:find("^kill")) and not n:find("^set_") then
                local np = #(m:get_param_types() or {})
                pcall(sdk.hook, m, function(args)
                    pcall(function()
                        local info = sdk.to_managed_object(args[2])
                        local go = info:call("get_GameObject")
                        local name = go:call("get_Name")
                        if ST.match ~= "" and not name:find(ST.match) then return end
                        local a = {}
                        for i = 1, np do a[#a + 1] = arg_s(args[2 + i]) end
                        ST.log[#ST.log + 1] = string.format("%.2f %s.%s(%s) %s state=%s failed=%s spawned=%s", os.clock(),
                            td:get_name(), n, table.concat(a, ","), name, tostring(safe(info.call, info, "get_currentStateHash")),
                            tostring(safe(info.call, info, "get_isLatestRequestFaild")), tostring(safe(info.call, info, "get_isSpawned")))
                        if #ST.log > 600 then table.remove(ST.log, 1) end
                    end)
                end, function(r) return r end)
            end
        end
    end
end
ST.take = function() local t = table.concat(ST.log, "\n") ST.log = {} return t end
return "spawn trace on"
