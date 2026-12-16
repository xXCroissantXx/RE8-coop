-- BOT ONLY. Notes every load's slot; SV.load_to = n: a load of a game slot goes to slot n instead.
SV = SV or { seen = {} }
if not SV.load_hooked then
    SV.load_hooked = true
    local td = sdk.find_type_definition("app.SaveLoadManager")
    sdk.hook(td:get_method("StartLoad"), function(args)
        local ty, slot = sdk.to_int64(args[4]) & 0xffffffff, sdk.to_int64(args[5]) & 0xffffffff
        local to = ty == 2404115129 and SV.load_to or nil
        if to then args[5] = sdk.to_ptr(to) end
        SV.seen[#SV.seen + 1] = string.format("StartLoad type=%d slot=%d%s", ty, slot, to and " -> " .. to or "")
    end, function(r) return r end)
    sdk.hook(sdk.find_type_definition("app.SaveLoadFlowManager"):get_method("useContinueSlotNumber"), function() end, function(r)
        SV.seen[#SV.seen + 1] = "useContinueSlotNumber = " .. (sdk.to_int64(r) & 0xffffffff)
        return r
    end)
end
return "hooked"
