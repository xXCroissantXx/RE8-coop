-- t_drop_rules.lua (dev test): what a discarded item may be when it goes to the friend (coop8_items.lua), read from the
-- game's item data: supplies (ammo, medicine, materials, treasure, food...) are shared; weapons, key items, recipes,
-- maps, money and an item the game doesn't know aren't. The item's name comes from the game's own text; the
-- village start's enemy-drop pool (slot 3) holds herbs and no handgun ammo (bot A, 2026-11-30).
if not (coop8_items_shareable and coop8_items_item_name and coop8_items_pool_free) then return "FAIL: no drop functions" end
local CASES = {
    { 1179972000, true, "Handgun Ammo" }, { 2182652875, true, "Magnum Ammo" }, { 1166469749, true, "Herb" },
    { 3383820218, true, "Crystal Skull" }, { 2501715407, false, "Family Photo" }, { 2292458104, false, "Knife" },
    { 3460856922, false, "Recipe: Handgun Ammo" }, { 3196868754, false, nil }, { 12345, false, nil },
}
local bad, notes = {}, {}
for _, c in ipairs(CASES) do
    local ok = coop8_items_shareable(c[1])
    if ok ~= c[2] then bad[#bad + 1] = string.format("%d shareable=%s (want %s)", c[1], tostring(ok), tostring(c[2])) end
    if c[3] then
        local n = coop8_items_item_name(c[1])
        if n ~= c[3] then bad[#bad + 1] = string.format("%d named '%s' (want '%s')", c[1], tostring(n), c[3]) end
    end
end
local herbs, ammo = coop8_items_pool_free(1166469749), coop8_items_pool_free(1179972000)
notes[#notes + 1] = string.format("drop pool here: %d herbs, %d handgun ammo", herbs, ammo)
if not (herbs > 0 and ammo == 0) then bad[#bad + 1] = "pool: want herbs > 0 and no handgun ammo" end
return (#bad == 0 and "PASS " or "FAIL ") .. table.concat(notes, "; ") .. (#bad > 0 and ("; problems: " .. table.concat(bad, "; ")) or "")
