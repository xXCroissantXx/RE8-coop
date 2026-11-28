local WANT = "knife"
-- equip the bot's first gun (or its knife) the game's own way: PlayerWeaponChange.requestUseItem(ItemCore, false, false)
local inv = sdk.get_managed_singleton("app.InventoryManager"):call("get_activeInventory")
local items = inv:call("get_items")
local gun, knife
for i = 0, items:call("get_Count") - 1 do
  local it = items:call("get_Item", i)
  local tn = it:get_type_definition():get_name()
  if tn == "WeaponGunCore" and not gun then gun = it elseif tn == "WeaponMeleeCore" and not knife then knife = it end
end
local u = nil
for _, k in ipairs(B.player():call("get_Components"):get_elements()) do if k:get_type_definition():get_full_name():find("^app.PlayerUpdater") then u = k end end
local wc = u:call("get_playerWeaponChange")
local pick = (WANT == "knife" and knife) or gun or knife
if not pick then return "no weapon in the inventory" end
local ok, r = pcall(wc.call, wc, "requestUseItem", pick, false, false)
return "requestUseItem(" .. pick:get_type_definition():get_name() .. ") ok=" .. tostring(ok) .. " -> " .. tostring(r)
