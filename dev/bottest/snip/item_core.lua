local out = {}
for _, name in ipairs({"app.ItemCore", "app.ItemWork", "app.InventoryManager", "app.ItemDetailData", "app.ItemDataHolder", "app.ItemInfo"}) do
  local td = sdk.find_type_definition(name)
  if not td then out[#out+1] = name .. ": none" else
  for _, m in ipairs(td:get_methods()) do local n = m:get_name():lower()
    if n:find("categ") or n:find("type") or n:find("key") or n:find("data") or n:find("kind") or n:find("define") then out[#out+1] = name .. "." .. m:get_name() .. "(" .. m:get_num_params() .. ") -> " .. (m:get_return_type() and m:get_return_type():get_full_name() or "?") end end
  for _, f in ipairs(td:get_fields()) do local n = f:get_name():lower()
    if n:find("categ") or n:find("type") or n:find("key") or n:find("data") or n:find("kind") then out[#out+1] = name .. " field " .. f:get_name() .. " : " .. f:get_type():get_full_name() end end
  end
end
return table.concat(out, "\n")
