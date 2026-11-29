-- dev only: press input ids on this bot's own InputUpdater.isRequested. PRESS[id] = until (os.clock()).
PRESS = PRESS or {}
if not PRESS_HOOKED then
  PRESS_HOOKED = true
  local ans = nil
  sdk.hook(sdk.find_type_definition("app.Input.InputUpdater"):get_method("isRequested"), function(args)
    ans = nil
    local id = sdk.to_int64(args[3]) & 0xFFFFFFFF
    local u = PRESS[id]
    if u and os.clock() < u then ans = true end
  end, function(r) if ans then ans = nil return sdk.to_ptr(1) end return r end)
end
return "press ready"
