local out = {}
local function all(td, pat)
  local name = td:get_full_name()
  for _, m in ipairs(td:get_methods()) do if not pat or m:get_name():lower():find(pat) then out[#out+1] = name .. "." .. m:get_name() .. "(" .. m:get_num_params() .. ") -> " .. (m:get_return_type() and m:get_return_type():get_full_name() or "?") end end
  for _, f in ipairs(td:get_fields()) do if not pat or f:get_name():lower():find(pat) then out[#out+1] = name .. " field " .. f:get_name() .. " : " .. f:get_type():get_full_name() end end
end
local im = sdk.get_managed_singleton("app.InventoryManager")
local inv = im:call("get_activeInventory")
local items = inv:call("get_items")
local it = items:call("get_Item", 0)
out[#out+1] = "item type " .. it:get_type_definition():get_full_name()
all(it:get_type_definition())
local w = it:call("get_work")
if w then out[#out+1] = "work " .. w:get_type_definition():get_full_name() all(w:get_type_definition()) end
local ud = im:call("get_userdata")
if ud then all(ud:get_type_definition()) end
return table.concat(out, "\n")
