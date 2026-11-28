-- stick_axis.lua (dev only): while ST.on, answers getStickForce(move) = ST.force and getStickValue(ST.id) = ST.val.
ST = ST or { on = false, force = 1.0, id = 0, val = -1.0 }
if not ST.hooked then
    ST.hooked = true
    local td = sdk.find_type_definition("app.Input.InputUpdater")
    local fa, va = false, false
    sdk.hook(td:get_method("getStickForce"), function(args)
        fa = ST.on and (sdk.to_int64(args[3]) & 0xFFFFFFFF) == 3545091776
    end, function(r) if fa then fa = false return sdk.float_to_ptr(ST.force) end return r end)
    sdk.hook(td:get_method("getStickValue"), function(args)
        va = ST.on and (sdk.to_int64(args[3]) & 0xFFFFFFFF) == ST.id
    end, function(r) if va then va = false return sdk.float_to_ptr(ST.val) end return r end)
end
return "ok"
