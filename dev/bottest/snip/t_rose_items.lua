-- t_rose_items.lua (bot test, 2026-12-22): Shadows of Rose names her supply folders "c10_1_ItemSet_Resource_Separetor_02",
-- "c10_3_ItemSet_Resource" (the main story: "..._ItemSet_ResourceItem_Separetor_02"), with weapon parts and the RW-Variant
-- Flasks among the supplies. Ammo, materials and healing follow "Supplies"; parts, weapons and flasks stay each player's own;
-- a flask is a key item to the game (category 6): one used here mustn't leave the friend's bag. Names from the game (bot B).
local bad, n = {}, 0
local function eq(what, got, want) n = n + 1 if got ~= want then bad[#bad + 1] = what .. ": " .. tostring(got) end end
local sup, placed, own = coop8_items_is_supply, coop8_items_placed, coop8_items_handover
if not (sup and placed) then return "FAIL coop8_items_is_supply / _placed missing" end
eq("her handgun bullets", sup("c10_1_ItemSet_Resource_Separetor_08/SpawnInfo_HandGun_Bullet_Ch10_017"), true)
eq("her shotgun shells", sup("c10_3_ItemSet_Resource/SpawnInfo_ShotGun_Bullet_Ch10_014"), true)
eq("her herbs", sup("c10_1_ItemSet_Resource_Separetor_02/SpawnInfo_Material_Herb_Ch10_060"), true)
eq("a random one", sup("c10_1_ItemSet_Resource_Separetor_03/ItemSpawnInfoRandomDrop_021"), true)
eq("a grenade", sup("c10_1_ItemSet_Resource_Separetor_04/SpawnInfo_HandGranade_Ch10_031"), true)
eq("before the boss", sup("c10_1_ItemSet_Resource_Boss/SpawnInfo_CureSpray_Ch10_001"), true)
eq("a weapon part", sup("c10_1_ItemSet_Resource_Separetor_02/SpawnInfo_CustomPartsHandgunLinearCompensator_Ch10_019"), false)
eq("a flask", sup("c10_1_ItemSet_Resource_Separetor_05/SpawnInfo_ReinforcementShard2_Ch10_030"), false)
eq("her shotgun", sup("c10_3_ItemSet_Resource/SpawnInfo_ShotGun_Ch10_001"), false)
eq("her key items", sup("c10_1_ItemSet_KeyItem/SpawnInfo_MaskACh10_005"), false)
eq("the main story's supplies", sup("c02_1_ItemSet_ResourceItem_Separetor_02/SpawnInfo_HandGun_Bullet_001"), true)
eq("the main story's keys", sup("st10_ItemSet_KeyItem/SpawnInfo_VillageTrackKeyAndDriver_006"), false)
eq("a placement of hers", placed("c10_1_ItemSet_KeyItem/SpawnInfo_MaskACh10_005"), true)
eq("an enemy's drop slot", placed("c10_1_ItemSet_Resource_Boss/ItemSpawnInfo_EmDrop_09"), false)
eq("a gift's drop slot", placed("c10_1_ItemSet_Gift/ItemSpawnInfo_GiftDrop_09"), false)
for i, id in ipairs({ 3926554463, 115291557, 99244898, 4283333959 }) do eq("flask " .. i .. " is each their own", own(id), false) end
-- (its kind is read from the game's item list; the main story's hasn't got her things: nil, asked again later)
if coop8_rose_here() then eq("her Bronze Mask goes to both", own(4184743477), true)
else eq("her Bronze Mask, in the main story: not known", own(4184743477), nil) end
return (#bad == 0 and "PASS " or "FAIL ") .. (n - #bad) .. "/" .. n .. (#bad > 0 and " | " .. table.concat(bad, " | ") or "")
