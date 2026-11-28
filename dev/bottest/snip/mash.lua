-- mash.lua (dev only): while MS.on, answers InputUpdater.isRequested(MS.id) alternately true and false (MS.every
-- calls each), like a button being mashed; MS.hold = true answers true all the time. Other ids are left alone.
MS = MS or { on = false, id = 0, every = 4, n = 0, hold = false }
if not MS.hooked then
    MS.hooked = true
    local td = sdk.find_type_definition("app.Input.InputUpdater")
    local ans = nil
    sdk.hook(td:get_method("isRequested"), function(args)
        ans = nil
        if not MS.on then return end
        if (sdk.to_int64(args[3]) & 0xFFFFFFFF) ~= MS.id then return end
        MS.n = MS.n + 1
        if MS.hold then ans = true else ans = (math.floor(MS.n / MS.every) % 2) == 0 end
    end, function(r)
        if ans ~= nil then local a = ans ans = nil return sdk.to_ptr(a and 1 or 0) end
        return r
    end)
end
return "ok"
