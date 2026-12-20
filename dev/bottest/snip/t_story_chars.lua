-- t_story_chars.lua (dev test, playtest 2026-12-19). Bosses and story characters are never brought out on the friend's
-- word: each game's own story brings them out. Brought out that way they had none of their script:
--   - the Duke (c02_2_Merchant/em4070_SpawnInfo): asked 30 times in the owner's game, never really came out, invisible
--     in the world and in his cutscene for the rest of the session;
--   - Lady D in the cellar (c02_2_EnemySet_Madam/em1000_SpawnInfo_04): an idle copy in the owner's game, which the
--     friend's game then copied after its own had left by the story;
--   - a daughter (c02_2_EnemySet_Witch/em1262_Spawn_Witch_00): out early in the friend's game, missing from the
--     cutscene that brings her out.
-- Ordinary enemies (lycans, moroaica, animals) are still brought out as before. Lady D walking the castle is each
-- game's own too (never driven from the friend's): driven, she stood idle where the friend's story had walked her out.
local f = coop8_enemies_force_ok
if not f then return "FAIL coop8_enemies_force_ok missing" end
local bad, n = {}, 0
local function want(what, got, w)
    n = n + 1
    if got ~= w then bad[#bad + 1] = what .. ": " .. tostring(got) .. " (want " .. tostring(w) .. ")" end
end
-- story characters and bosses: never
want("the Duke", f("", "c02_2_Merchant/em4070_SpawnInfo"), false)
want("the Duke's carriage", f("", "c02_2_Merchant/em4070_CarriageSpawnInfo_Entrance"), false)
want("Lady D (cellar)", f("", "c02_2_EnemySet_Madam/em1000_SpawnInfo_04"), false)
want("Lady D (tower)", f("", "c02_2_EnemySet_MadamTower/em1000_SpawnInfo_MadamTower"), false)
want("Lady D's boss form", f("", "c02_2_EnemySet_MutationMadamBoss/em1230_SpawnInfo"), false)
want("a daughter (hall)", f("", "c02_2_EnemySet_Witch/em1261_Spawn_Witch_00"), false)
want("a daughter (cellar)", f("", "c02_2_EnemySet_Witch/em1262_Spawn_Witch_00"), false)
want("a daughter (bed)", f("", "c02_2_EnemySet_WitchBedEvent/em1260_Spawn_BedEvent_00"), false)
want("a villager", f("", "c02_1_NpcSet_03/em4101_SpawnInfo_00"), false)
want("the old woman", f("", "c02_1_NpcSet_01/em4091_SpawnInfo_01"), false)
want("Angie", f("", "c02_3_EnemySet_Angie/em1370_SpawnInfo_00"), false)
want("the baby", f("", "c02_3_EnemySet_DummyRose/em1380_SpawnInfo"), false)
-- (playtest 2026-12-19, second time) a cutscene's own actors ("..._EV_<n>"): each game's scene brings them out. The
-- hand-bite lycan, forced out in the friend's game on the owner's word, stayed invisible in the owner's own scene.
want("the hand-bite lycan", f("", "c02_1_Barn_Event_03/em1240_EV_00"), false)
want("its second", f("", "c02_1_Barn_Event_03/em1240_EV_01"), false)
want("the fight after it (still shared)", f("", "c02_1_Barn_Event_01/em1240_SpawnInfo_Event_00"), true)
want("Heisenberg", f("", "c02_7_EnemySet_boss/em1310_SpawnInfo"), false)
want("Miranda", f("", "c03_2_EnemySet_Miranda/em1320_SpawnInfo"), false)
-- ordinary enemies: as before
want("a barn lycan", f("", "c02_1_Barn_01/em1240_SpawnInfo_R_NewStableC_0"), true)
want("a cellar moroaica", f("", "c02_2_Prison/em1250_Prison_C_01"), true)
want("a crow", f("", "c02_1_AnimalSet_01/em3000_SpawnInfo_C_02"), true)
want("a court lycan", f("WindowBreakJumpIn", "c02_1_Court/em1240_Court_A_02"), true)
-- the barn's rallying lycan stays left to each game (2026-12-05), with or without its id
want("Inspire, with an id", f("Inspire", "c02_1_Barn_01/em1240_SpawnInfo_I_Eat"), false)
want("Inspire, no id", f("Inspire"), false)
want("no entrance, no id", f(""), true)
want("unread entrance, no id", f(nil), true)
-- driven from the friend's game: never the Duke or Lady D walking the castle; her last form and the daughters are fought
local pp = coop8_enemies_puppetable
if not pp then return "FAIL coop8_enemies_puppetable missing" end
want("Duke driven from the friend's", pp("c02_2_Merchant/em4070_SpawnInfo"), false)
want("Lady D driven from the friend's", pp("c02_2_EnemySet_Madam/em1000_SpawnInfo_04"), false)
want("Lady D's last form driven", pp("c02_2_EnemySet_MutationMadamBoss/em1230_SpawnInfo"), true)
want("a daughter driven", pp("c02_2_EnemySet_Witch/em1262_Spawn_Witch_00"), true)
want("a lycan driven", pp("c02_1_Barn_01/em1240_SpawnInfo_R_NewStableC_0"), true)
if #bad > 0 then return "FAIL " .. table.concat(bad, "; ") end
return "PASS " .. n .. " cases"
