-- t_merchant_own.lua (dev test): the Duke stays each game's own (coop8_enemies.lua, 2026-11-30). In the castle save
-- (slot 4) bot A's game took its Duke over from B's ("follows the friend's: c02_2_Merchant/em4070_SpawnInfo": his AI
-- off, moved by the other game) - the shop is each player's own. Now no em4070 spawn (the Duke, his carriage) is ever
-- run from the friend's game; other characters still are.
--   TM1 the Duke and his carriage aren't taken over; a lycan, a villager and an animal can be;
--   TM2 no Duke is held from the friend's game now (a game holding one before gets it back when the script reloads).
if not coop8_enemies then return "FAIL: no enemies script" end
local bad = {}
local take = coop8_enemies_puppetable
if not take then bad[#bad + 1] = "TM1 no coop8_enemies_puppetable"
else
    for id, want in pairs({ ["c02_2_Merchant/em4070_SpawnInfo"] = false, ["c02_2_Merchant/em4070_CarriageSpawnInfo_Entrance"] = false,
            ["c02_1_Barn_Event_03/em1240_EV_00"] = true, ["c02_1_NpcSet_06/em1110_SpawnInfo_NpcSet_06"] = true,
            ["c02_1_AnimalSet_01/em3010_SpawnInfo_00"] = true }) do
        if take(id) ~= want then bad[#bad + 1] = "TM1 " .. id .. " -> " .. tostring(take(id)) end
    end
end
local held = {}
for id in pairs(coop8_enemies.puppets or {}) do if id:find("/em4070_", 1, true) then held[#held + 1] = id end end
if #held > 0 then bad[#bad + 1] = "TM2 held from the friend's game: " .. table.concat(held, ", ") end
return (#bad == 0 and "PASS" or "FAIL") .. " the Duke stays each game's own; problems: " .. (#bad == 0 and "none" or table.concat(bad, "; "))
