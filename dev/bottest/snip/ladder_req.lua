-- ladder_req.lua (dev only, read-only hook): what each EventActionController.requestTask asks for.
LR = LR or { log = {} }
if not LR.hooked then
    LR.hooked = true
    local m = sdk.find_type_definition("app.EventActionController"):get_method("requestTask")
    LR.ptype = m:get_param_types()[1]:get_full_name()
    sdk.hook(m, function(args)
        local ok, s = pcall(function()
            local t = sdk.to_managed_object(args[3])
            if not t then return "nil" end
            local parts = { t:get_type_definition():get_full_name() }
            for _, n in ipairs({ "getRootName", "getTargetName" }) do
                local ok2, v = pcall(t.call, t, n) if ok2 and v then parts[#parts + 1] = n .. "=" .. tostring(v) end
            end
            local ok3, go = pcall(t.call, t, "getOwnerBehavior")
            if ok3 and go then local ok4, g = pcall(go.call, go, "get_GameObject") if ok4 and g then parts[#parts + 1] = "owner=" .. g:call("get_Name") end end
            return table.concat(parts, " ")
        end)
        local o = sdk.to_managed_object(args[2])
        local who = o and pcall(o.call, o, "get_GameObject") and o:call("get_GameObject"):call("get_Name") or "?"
        LR.log[#LR.log + 1] = string.format("%.2f %s requestTask %s", os.clock(), who, ok and s or ("err " .. tostring(s)))
        if #LR.log > 200 then table.remove(LR.log, 1) end
    end, function(r) return r end)
end
return "ok param=" .. tostring(LR.ptype)
