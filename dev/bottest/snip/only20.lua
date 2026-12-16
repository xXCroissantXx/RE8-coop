-- only20.lua (dev test t_coopsave_real.py): a second save guard, beside coop8_saveguard.lua. SaveViaStart is skipped unless it is
-- a game save to slot 20 and ONLY20.open is true; anything it can't read is skipped. It never changes what the normal guard does.
if not ONLY20 then
    ONLY20 = { open = false, log = {} }
    sdk.hook(sdk.find_type_definition("app.SaveLoadManager"):get_method("SaveViaStart"), function(args)
        local ok, pass, what = pcall(function()
            local tn = sdk.to_managed_object(args[4]):get_type_definition():get_full_name()      -- (the records; args[3]: where to)
            local slot = sdk.to_managed_object(args[3]):get_field("SlotNo")
            return ONLY20.open == true and tn == "app.SaveDataGameSlot" and slot == 20, tn .. " " .. tostring(slot)
        end)
        ONLY20.log[#ONLY20.log + 1] = (ok and what or "unreadable") .. (ok and pass and " pass" or " refused")
        if not (ok and pass) then return sdk.PreHookResult.SKIP_ORIGINAL end
    end, function(r) return r end)
end
return "hooked"
