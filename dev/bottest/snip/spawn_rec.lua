-- spawn_rec.lua (dev only, observe-only hook): every SpawnInfo.requestSpawn the game makes, with the spawn point,
-- the state value, the requester (type and plain fields) and whether the request failed one frame later.
-- SPR.dump() returns the log.
SPR = SPR or { log = {}, on = true }
if not SPR.hooked then
    SPR.hooked = true
    local td = sdk.find_type_definition("app.Spawn.SpawnInfo")
    local m = td:get_method("requestSpawn")
    sdk.hook(m, function(args)
        if not SPR.on then return end
        pcall(function()
            local info = sdk.to_managed_object(args[2])
            local go = info and info:call("get_GameObject")
            local name = go and go:call("get_Name") or "?"
            local f = go and go:call("get_Folder")
            local st = sdk.to_int64(args[3]) & 0xFFFFFFFF
            local req = sdk.to_managed_object(args[4])
            local rs = "nil"
            if req then
                local s = { req:get_type_definition():get_full_name() }
                for _, fd in ipairs(req:get_type_definition():get_fields()) do
                    local ok, v = pcall(fd.get_data, fd, req)
                    if ok and v ~= nil then
                        if type(v) == "userdata" then
                            local ok2, n = pcall(function() return v:get_type_definition():get_full_name() end)
                            v = ok2 and ("<" .. n .. ">") or "<ud>"
                        end
                        s[#s + 1] = fd:get_name() .. "=" .. tostring(v)
                    end
                end
                rs = table.concat(s, ",")
            end
            SPR.log[#SPR.log + 1] = string.format("%.1f %s/%s state=%d req=%s", os.clock(), f and f:call("get_Name") or "?", name, st, rs)
            if #SPR.log > 200 then table.remove(SPR.log, 1) end
        end)
    end, function(r) return r end)
end
SPR.dump = function() return table.concat(SPR.log, "\n") end
return "spawn recorder on"
