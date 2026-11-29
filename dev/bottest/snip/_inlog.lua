-- dev only: log GUIManager input checks that return true (hash, driver type, method)
INLOG = INLOG or { hooked = false, log = {} }
INLOG.log = {}
if not INLOG.hooked then
  INLOG.hooked = true
  local td = sdk.find_type_definition("app.GUIManager")
  for _, m in ipairs(td:get_methods()) do
    local n = m:get_name()
    if n:find("^isInputRequested") then
      local np = #(m:get_param_types() or {})
      local ctx = {}
      pcall(sdk.hook, m, function(args)
        local t = thread.get_hook_storage()
        t.h = (np >= 1) and (sdk.to_int64(args[3]) & 0xFFFFFFFF) or -1
        t.d = (np >= 2) and args[4] or nil
      end, function(ret)
        pcall(function()
          if (sdk.to_int64(ret) & 1) == 1 then
            local t = thread.get_hook_storage()
            local dn = "?"
            if t.d then local o = sdk.to_managed_object(t.d) dn = o and o:get_type_definition():get_full_name() or "?" end
            local key = n .. "/" .. np .. " h=" .. tostring(t.h) .. " drv=" .. dn
            INLOG.log[#INLOG.log + 1] = string.format("%.2f %s", os.clock(), key)
            if #INLOG.log > 200 then table.remove(INLOG.log, 1) end
          end
        end)
        return ret
      end)
    end
  end
end
return "logging"
