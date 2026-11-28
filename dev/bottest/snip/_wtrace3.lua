_G.WTR3 = _G.WTR3 or { on = false, seen = {} }
if not _G.WTR3_HOOKED then
  _G.WTR3_HOOKED = true
  local td = sdk.find_type_definition("app.WwiseContainerApp")
  for _, m in ipairs(td:get_methods()) do
    if m:get_name() == "triggered" then
      pcall(sdk.hook, m, function(args)
        if not _G.WTR3.on then return end
        pcall(function()
          local owner = sdk.to_managed_object(args[2]):call("get_GameObject"):call("get_Name")
          local ri = sdk.to_managed_object(args[4])
          local k = owner .. " trigger=" .. tostring(ri:call("get_TriggerId")) .. " event=" .. tostring(ri:call("get_EventId"))
          _G.WTR3.seen[k] = (_G.WTR3.seen[k] or 0) + 1
        end)
      end, function(r) return r end)
    end
  end
end
return "trace3 ready"
