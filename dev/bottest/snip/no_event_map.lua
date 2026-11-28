-- no_event_map.lua (dev only, bot copies): a story event that opens the map (GUISubMenu.openEventSubMenu, e.g. at the
-- barn's end) is logged and not opened: a bot can't close it, and its story then sits on it (2026-11-28).
-- openEventSubMenu returns an ExecuteResult value (an enum, not an object): when skipped, 0 is handed back.
NEM = NEM or { n = 0 }
if not NEM.hooked then
    NEM.hooked = true
    local m = sdk.find_type_definition("app.GUISubMenu"):get_method("openEventSubMenu")
    sdk.hook(m, function(args)
        NEM.n = NEM.n + 1
        NEM.skipped = true
        log.info("[bot] story map not opened (bot copy), #" .. NEM.n)
        return sdk.PreHookResult.SKIP_ORIGINAL
    end, function(r)
        if NEM.skipped then NEM.skipped = false return sdk.to_ptr(0) end
        return r
    end)
end
return "event map off (" .. tostring(sdk.find_type_definition("app.GUISubMenu"):get_method("openEventSubMenu"):get_return_type():get_full_name()) .. ")"
