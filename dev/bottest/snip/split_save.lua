-- split_save.lua (dev test split_real.py): the game's own save to slot SPLIT_SLOT, in its update
SPLIT_DO = SPLIT_SLOT
if not SPLIT_HOOK then
    SPLIT_HOOK = true
    re.on_pre_application_entry("UpdateBehavior", function()
        if not SPLIT_DO then return end
        local n = SPLIT_DO SPLIT_DO = nil
        local ok, e = pcall(function()
            sdk.get_managed_singleton("app.SaveLoadManager"):call("SetPermissionSave", true)
            sdk.find_type_definition("app.SaveLoadHelper"):get_method("StartSaveAuto(System.Object, System.Int32, System.Boolean)"):call(nil, nil, n, false)
        end)
        SPLIT_SAID = tostring(ok) .. " " .. tostring(e)
    end)
end
return "asked"
