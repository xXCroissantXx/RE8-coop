-- t_item_handover.lua (dev test, instant): what the friend picks up from a placement is handed over (put in our bag,
-- our copy taken out of the world) only for key items (coop8_items.lua handover; owner 2026-11-30: the friend's game
-- crashed firing the owner's shotgun, put in their bag with createAndAddItem, and froze picking up the knife whose copy
-- was taken out mid pick-up). Weapons stay each player's own: the knife, the first handgun, the M1897 shotgun; key
-- items go over: the chain cutter, the Iron Insignia Key-like 2501715407 the owner's re-sync sent.
if not coop8_items_handover then return "FAIL: coop8_items_handover missing" end
local CASES = {
    { 2292458104, false, "knife" }, { 97158149, false, "first handgun (LEMI)" }, { 2838037082, false, "M1897 shotgun" },
    { 1664342338, true, "chain cutter" }, { 2501715407, true, "key item from the re-sync" },
    { 0, false, "no item" }, { 12345, false, "an id with no item" },
}
local bad, n = {}, 0
for _, c in ipairs(CASES) do
    local got = coop8_items_handover(c[1]) == true
    n = n + 1
    if got ~= c[2] then bad[#bad + 1] = string.format("%s (%d): %s, want %s", c[3], c[1], tostring(got), tostring(c[2])) end
end
return (#bad == 0 and "PASS " or "FAIL ") .. string.format("%d items; wrong: %s", n, #bad == 0 and "none" or table.concat(bad, "; "))
