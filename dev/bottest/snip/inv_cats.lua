local im = sdk.get_managed_singleton("app.InventoryManager")
local o = {}
for _, getter in ipairs({"get_activeInventory"}) do
local inv = im:call(getter)
local items = inv:call("get_items")
for i = 0, items:call("get_Count") - 1 do
  local it = items:call("get_Item", i)
  local w = it:call("get_work")
  local go = it:call("get_GameObject")
  o[#o+1] = string.format("%s cat=%s id=%s n=%s %s", getter, tostring(w:get_field("ItemCategoryHash")), tostring(w:get_field("ItemID")), tostring(w:get_field("StackSize")), go and go:call("get_Name") or "?")
end end
local td = im:get_type_definition()
for _, m in ipairs(td:get_methods()) do local n = m:get_name() if n:find("Inventor") or n:find("^get_") then o[#o+1] = "IM." .. n .. "(" .. m:get_num_params() .. ") -> " .. (m:get_return_type() and m:get_return_type():get_full_name() or "?") end end
return table.concat(o, "\n")
