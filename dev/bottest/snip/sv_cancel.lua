-- BOT ONLY: CANCEL_GO = os.clock() + s: the open save screen sees its "Close" (1883353458) asked for, once. Never the confirm.
if not CANCEL_HOOKED2 then CANCEL_HOOKED2 = true
    for _, m in ipairs(sdk.find_type_definition("app.GUIManager"):get_methods()) do
        if m:get_name() == "isInputRequested" and #(m:get_param_types() or {}) == 3 then
            sdk.hook(m, function(args) thread.get_hook_storage().close = sdk.to_int64(args[3]) & 0xffffffff == 1883353458 end, function(r)
                if CANCEL_GO and os.clock() < CANCEL_GO and thread.get_hook_storage().close then CANCEL_GO = nil return sdk.to_ptr(1) end
                return r
            end)
        end
    end
end
return "cancel ready"
