-- ch_own.lua (dev): this player's own things (bag, box, files, recipes; health, weapon, upgrades) as text
local secs, list = coop8_hostworld_snapshot()
local want = { ["app.InventoryManager.SaveData"] = 1, ["app.ItemBoxManager.SaveData"] = 1, ["app.FileManager.SaveData"] = 1, ["app.RecipeManager.SaveData"] = 1 }
local o = {}
for _, s in ipairs(secs) do
    local n = s:get_type_definition():get_full_name()
    if want[n] then o[#o + 1] = table.concat(coop8_hostworld_write({ s }), "|") end
    if n == "app.PlayerInfo_SaveSection" then for _, f in ipairs({ "SaveEquipWpRight", "SaveHealth1Custom", "SaveHealth2Custom", "SaveHealth3Custom", "SaveGuard1Custom", "SaveGuard2Custom", "SaveAgility1Custom" }) do o[#o + 1] = f .. "=" .. tostring(s:get_field(f)) end end
end
pcall(list.call, list, "Clear")
return table.concat(o, "\n")
