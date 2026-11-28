_G.BOT_STICK = _G.BOT_STICK or { lv = 0, lh = 0, rv = 0, rh = 0, on = false, calls = 0 }
if not _G.BOT_STICK_HOOKED then
    _G.BOT_STICK_HOOKED = true
    local td = sdk.find_type_definition("app.HIDPad")
    for _, pair in ipairs({ { "getStickLeftVertical", "lv" }, { "getStickLeftHorizontal", "lh" }, { "getStickRightVertical", "rv" }, { "getStickRightHorizontal", "rh" } }) do
        local m = td:get_method(pair[1])
        sdk.hook(m, function(args) end, function(ret)
            local S = _G.BOT_STICK
            if not S.on then return ret end
            S.calls = S.calls + 1
            return sdk.float_to_ptr(S[pair[2]])
        end)
    end
end
return "stick hooks in"
