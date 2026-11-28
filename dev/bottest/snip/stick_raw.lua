-- stick_raw.lua (dev only, READ-ONLY hook): records the raw 64-bit return of getCameraStickDirectionVec, to learn
-- whether it is the two floats themselves, 0, or an address. It never changes the return value.
-- (Replacing it with two packed floats crashed copy B, 2026-11-27 20:49.)
SR2 = SR2 or { vals = {}, n = 0 }
if not SR2.hooked then
    SR2.hooked = true
    local td = sdk.find_type_definition("app.Input.InputUpdater")
    sdk.hook(td:get_method("getCameraStickDirectionVec"), function(args) end, function(r)
        SR2.n = SR2.n + 1
        local v = sdk.to_int64(r)
        SR2.vals[string.format("%016x", v)] = (SR2.vals[string.format("%016x", v)] or 0) + 1
        return r
    end)
end
SR2.dump = function()
    local o = { "calls=" .. SR2.n }
    for k, c in pairs(SR2.vals) do o[#o + 1] = k .. " x" .. c end
    return table.concat(o, " ")
end
return "ok"
