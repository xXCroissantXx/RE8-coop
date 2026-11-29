-- dev only: put a gun (or the weapon of type GUN_TYPE_NAME) in this bot's hands, like the fight bot's housekeeping
local u
for _, c in ipairs(B.player():call("get_Components"):get_elements()) do if c:get_type_definition():get_full_name():find("^app.PlayerUpdater") then u = c end end
local im = sdk.get_managed_singleton("app.InventoryManager")
local inv = im:call("get_activeInventory")
local items = inv:call("get_items")
local names = {}
local pick
for i = 0, items:call("get_Count") - 1 do
  local it = items:call("get_Item", i)
  local tn = it:get_type_definition():get_name()
  local go = it:get_field("<owner>k__BackingField")
  local nm = go and go:call("get_Name") or "?"
  names[#names + 1] = tn .. ":" .. nm
  if not pick and tn == (WANT_TYPE or "WeaponGunCore") and (not WANT_NAME or nm == WANT_NAME) then pick = it end
end
local ok = pick and pcall(u:call("get_playerWeaponChange").call, u:call("get_playerWeaponChange"), "requestUseItem", pick, false, false)
return "equip ok=" .. tostring(ok) .. " | inventory: " .. table.concat(names, " ")
