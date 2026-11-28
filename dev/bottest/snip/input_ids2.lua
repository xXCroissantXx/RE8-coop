_G.BOT_IN2 = _G.BOT_IN2 or { seen = {}, on = false }
if not _G.BOT_IN2_HOOKED then
  _G.BOT_IN2_HOOKED = true
  local td = sdk.find_type_definition("app.Input.InputUpdater")
  for _, name in ipairs({ "isRequested", "isRepeatRequested", "isRepeating", "getStickDirectionVec", "getAnalogButtonValue", "getCameraStickValue", "getCameraStickDirection", "getCameraStickDirectionVec", "getInputInfoGroup", "getGestureScale" }) do
    local m = td:get_method(name)
    if m then sdk.hook(m, function(args)
      if not _G.BOT_IN2.on then return end
      local id = sdk.to_int64(args[3]) & 0xFFFFFFFF
      local k = name .. ":" .. id
      _G.BOT_IN2.seen[k] = (_G.BOT_IN2.seen[k] or 0) + 1
    end, function(r) return r end) end
  end
end
return "ok"
