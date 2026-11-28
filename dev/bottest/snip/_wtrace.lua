_G.WTR = _G.WTR or { on = false, seen = {} }
if not _G.WTR_HOOKED then
  _G.WTR_HOOKED = true
  for _, tn in ipairs({ "app.WwiseContainerApp", "via.wwise.WwiseContainer" }) do
    local td = sdk.find_type_definition(tn)
    for _, m in ipairs(td:get_methods()) do
      local n = m:get_name()
      if n == "trigger" or n == "triggered" or n == "triggerByFsm" then
        local ps = {} for _, q in ipairs(m:get_param_types()) do ps[#ps+1] = q:get_name() end
        local sig = tn .. "." .. n .. "(" .. table.concat(ps, ",") .. ")"
        pcall(sdk.hook, m, function(args)
          if not _G.WTR.on then return end
          local ids = {}
          for i, q in ipairs(ps) do
            if q == "UInt32" then ids[#ids+1] = tostring(sdk.to_int64(args[i + 2]) & 0xFFFFFFFF)
            elseif q == "String" then ids[#ids+1] = tostring(pcall(function() return sdk.to_managed_object(args[i + 2]):call("ToString") end) and sdk.to_managed_object(args[i + 2]):call("ToString")) end
          end
          local owner = "?"
          pcall(function() owner = sdk.to_managed_object(args[2]):call("get_GameObject"):call("get_Name") end)
          local k = sig .. " " .. owner .. " " .. table.concat(ids, ",")
          _G.WTR.seen[k] = (_G.WTR.seen[k] or 0) + 1
        end, function(r) return r end)
      end
    end
  end
end
return "trace ready"
