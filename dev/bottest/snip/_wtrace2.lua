_G.WTR2 = _G.WTR2 or { on = false, seen = {} }
if not _G.WTR2_HOOKED then
  _G.WTR2_HOOKED = true
  local td = sdk.find_type_definition("app.WwiseContainerApp")
  for _, m in ipairs(td:get_methods()) do
    if m:get_name() == "triggered" then
      pcall(sdk.hook, m, function(args)
        if not _G.WTR2.on then return end
        pcall(function()
          local owner = sdk.to_managed_object(args[2]):call("get_GameObject"):call("get_Name")
          local ri = sdk.to_managed_object(args[4])
          local s = {}
          if ri then
            local t = ri:get_type_definition()
            while t and t:get_full_name() ~= "System.Object" do
              for _, f in ipairs(t:get_fields()) do if not f:is_static() then local ok, v = pcall(f.get_data, f, ri)
                if ok and (type(v) == "number" or type(v) == "boolean" or type(v) == "string") then s[#s+1] = f:get_name() .. "=" .. tostring(v) end end end
              t = t:get_parent_type()
            end
            s[#s+1] = "type=" .. ri:get_type_definition():get_full_name()
          end
          local k = owner .. " " .. table.concat(s, " ")
          _G.WTR2.seen[k] = (_G.WTR2.seen[k] or 0) + 1
        end)
      end, function(r) return r end)
    end
  end
end
return "trace2 ready"
