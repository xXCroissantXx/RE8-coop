local out = {}
local p = sdk.get_managed_singleton("app.PropsManager"):get_field("<Player>k__BackingField")
local comps = p:call("get_Components"):get_elements()
for _, c in ipairs(comps) do
  local td = c:get_type_definition()
  local seen = {}
  while td do
    for _, m in ipairs(td:get_methods()) do
      local n = m:get_name()
      if (n:find("Crouch") or n:find("Squat") or n:find("crouch")) and (n:find("^get_") or n:find("^is")) and not seen[n] and #(m:get_param_types() or {}) == 0 then
        seen[n] = true
        local ok, v = pcall(m.call, m, c)
        out[#out+1] = td:get_full_name() .. "." .. n .. " = " .. tostring(ok and v)
      end
    end
    td = td:get_parent_type()
    if td and td:get_full_name():find("^via%.") then break end
  end
end
return table.concat(out, "\n")
