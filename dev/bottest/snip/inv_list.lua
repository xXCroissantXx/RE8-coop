-- inv_list.lua (dev, read-only): this game's active inventory: category, id, count; and the inventory's address
local im = sdk.get_managed_singleton("app.InventoryManager")
local inv = im:call("get_activeInventory")
local items = inv:call("get_items")
local o = { "inv@" .. string.format("%x", inv:get_address()) }
for i = 0, items:call("get_Count") - 1 do
  local w = items:call("get_Item", i):call("get_work")
  o[#o+1] = string.format("%s:%s:%s", tostring(w:get_field("ItemCategoryHash")), tostring(w:get_field("ItemID")), tostring(w:get_field("StackSize")))
end
return table.concat(o, " ")
