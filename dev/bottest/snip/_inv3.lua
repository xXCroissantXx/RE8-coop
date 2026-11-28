local im = sdk.get_managed_singleton("app.InventoryManager")
local inv = im:call("get_activeInventory")
local items = inv:call("get_items")
local o = {}
for i = 0, items:call("get_Count") - 1 do
  local it = items:call("get_Item", i)
  local s = {}
  for _, n in ipairs({ "get_ItemID", "get_itemID", "get_ID", "get_StackSize", "get_stackSize", "get_SlotNo" }) do
    local ok, v = pcall(it.call, it, n) if ok and v ~= nil then s[#s+1] = n:sub(5) .. "=" .. tostring(v) end
  end
  local go = pcall(it.call, it, "get_GameObject") and it:call("get_GameObject")
  o[#o+1] = it:get_type_definition():get_full_name() .. " " .. table.concat(s, " ") .. " go=" .. tostring(go and go:call("get_Name"))
end
local g = inv:call("findGuns", false, false)
o[#o+1] = "guns=" .. tostring(g and g:call("get_Count"))
return table.concat(o, "\n")
