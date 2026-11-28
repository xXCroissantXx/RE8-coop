if not _G.BOT_WALK_REQ_HOOKED then
  _G.BOT_WALK_REQ_HOOKED = true
  local m = sdk.find_type_definition("app.Input.InputUpdater"):get_method("isRequested")
  local mine = false
  sdk.hook(m, function(args)
    mine = _G.BOT_WALK and _G.BOT_WALK.on and (sdk.to_int64(args[3]) & 0xFFFFFFFF) == 2111799194
  end, function(r)
    if mine then mine = false return sdk.to_ptr(1) end
    return r
  end)
end
return "walk request hook in"
