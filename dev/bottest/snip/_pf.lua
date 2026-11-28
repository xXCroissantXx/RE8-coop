local o = {}
local list = B.find_all("app.InventoryItemPrefabHolder")
o[#o+1] = "holders " .. #list
for _, h in ipairs(list) do
  local t = h:get_type_definition()
  for _, f in ipairs(t:get_fields()) do if not f:is_static() then local ok, v = pcall(f.get_data, f, h)
    local s = tostring(v)
    if ok and type(v) == "userdata" then
      local tn = pcall(function() return v:get_type_definition():get_full_name() end) and v:get_type_definition():get_full_name() or "?"
      s = tn
      local okc, n = pcall(v.call, v, "get_Count") if okc and n then s = s .. " count=" .. n end
      local okp, p = pcall(v.call, v, "get_Path") if okp and p then s = s .. " path=" .. p end
    end
    o[#o+1] = "  F " .. f:get_name() .. "=" .. s end end
  local go = h:call("get_GameObject") o[#o+1] = "  on " .. go:call("get_Name")
  break
end
return table.concat(o, "\n")
