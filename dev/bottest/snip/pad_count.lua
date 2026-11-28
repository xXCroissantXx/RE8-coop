-- Count calls of app.HIDPad.updateButton / isTrigger / isDown for 1 s (does the game read the pad while unfocused?)
if not _G.PADCOUNT then
    local C = { upd = 0, trig = 0, down = 0 }
    _G.PADCOUNT = C
    local td = sdk.find_type_definition("app.HIDPad")
    sdk.hook(td:get_method("updateButton"), function() C.upd = C.upd + 1 end, function(r) return r end)
    for _, m in ipairs(td:get_methods()) do
        if m:get_name() == "isTrigger" then sdk.hook(m, function() C.trig = C.trig + 1 end, function(r) return r end) end
        if m:get_name() == "isDown" then sdk.hook(m, function() C.down = C.down + 1 end, function(r) return r end) end
    end
end
local C = _G.PADCOUNT
local snap = { upd = C.upd, trig = C.trig, down = C.down, t = os.clock() }
local prev = _G.PADSNAP
_G.PADSNAP = snap
if not prev then return "counting; run again" end
local dt = snap.t - prev.t
return string.format("in %.1f s: updateButton=%d isTrigger=%d isDown=%d", dt, snap.upd - prev.upd, snap.trig - prev.trig, snap.down - prev.down)
