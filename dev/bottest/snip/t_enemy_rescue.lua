-- t_enemy_rescue.lua (dev test, pure): whose grab a friend's hit ends. Ordinary enemies only: a boss's grab is part of
-- its fight's script and plays out.   coop8_enemies_rescue_kind(id)
local kind = coop8_enemies_rescue_kind
if not kind then return "FAIL coop8_enemies_rescue_kind missing" end
local out, bad = {}, 0
local function check(id, want)
    local got = kind(id)
    local ok = got == want
    if not ok then bad = bad + 1 end
    out[#out + 1] = (ok and "ok   " or "BAD  ") .. id .. ": " .. tostring(got)
end
check("c02_1_Barn_01/em1240_SpawnInfo_I_Eat", true)          -- lycan
check("c02_2_EnemySet/em1250_SpawnInfo_01", true)            -- castle crawler
check("c02_2_EnemySet/em1270_SpawnInfo_01", true)            -- flyer
check("c02_7_EnemySet/em1030_SpawnInfo_01", true)            -- Soldat
check("c02_2_EnemySet/em1000_SpawnInfo", false)              -- Lady Dimitrescu
check("c02_2_EnemySet_MutationMadamBoss/em1230_SpawnInfo", false)
check("c02_4_EnemySet_Boss/em1302_SpawnInfo", false)         -- Moreau
check("c02_7_EnemySet/em1310_SpawnInfo", false)              -- Heisenberg
check("c02_1_CultHouse_02/em1360_SpawnInfo", false)          -- the grab-only actor at Luiza's house
check("no enemy in it", false)
return (bad == 0 and "PASS all" or ("FAIL " .. bad)) .. "\n" .. table.concat(out, "\n")
