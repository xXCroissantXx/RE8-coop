_G.BOT_SV = _G.BOT_SV or { on = false, ids = {}, hits = 0 }
if not _G.BOT_SV_HOOKED then
  _G.BOT_SV_HOOKED = true
  local m = sdk.find_type_definition("app.Input.InputUpdater"):get_method("getStickValue")
  local val = nil
  sdk.hook(m, function(args)
    val = nil
    if not _G.BOT_SV.on then return end
    val = _G.BOT_SV.ids[sdk.to_int64(args[3]) & 0xFFFFFFFF]
  end, function(r)
    if val then local v = val val = nil _G.BOT_SV.hits = _G.BOT_SV.hits + 1 return sdk.float_to_ptr(v) end
    return r
  end)
end
return "sv hooks in"
