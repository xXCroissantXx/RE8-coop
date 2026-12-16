local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
for _, c in ipairs(sc:call("findComponents(System.Type)", sdk.typeof("app.InteractManualSave")):get_elements()) do
    local p = c:call("get_GameObject"):call("get_Transform"):call("get_Position")
    if math.abs(p.x - 28.2) < 1 then
        c:call("OnSuccessInteract", sdk.get_managed_singleton("app.PropsManager"):get_field("<Player>k__BackingField"))
        return "opened"
    end
end
return "none"
