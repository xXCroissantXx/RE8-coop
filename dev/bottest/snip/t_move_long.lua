-- t_move_long.lua (dev only, no game): a boss taken back in the middle of a move whose clip loops: the game never ends it (coop8_enemies_move_long)
local F = coop8_enemies_move_long
if not F then return "FAIL no coop8_enemies_move_long" end
local bad, n = {}, 0
local function ok(what, got, want) n = n + 1 if got ~= want then bad[#bad + 1] = what end end
local function s(t) local r = { id = "c10_4_EnemySet_01/em1900_SpawnInfo", name = "FlySpiritBallSmall", active = 30, back = 12, moved = 0.2 } for k, v in pairs(t or {}) do r[k] = v end return r end
ok("Eveline in her spirit balls, 12 s after we took her back", F(s()), true)
ok("only 5 s: it may still end by itself", F(s({ back = 5 })), false)
ok("a new one of the same move, begun here since", F(s({ active = 4 })), false)
ok("begun just as we took her back", F(s({ active = 12.05 })), true)
ok("she is on her way somewhere (the baby's walk)", F(s({ moved = 3 })), false)
ok("Miranda, who throws them too", F(s({ id = "c02_8_EnemySet_01/em1320_SpawnInfo_00" })), true)
-- (others stand still for longer on purpose: he is hidden for 30 s, it searches a room, a daughter freezes)
ok("the Executioner under the ground", F(s({ id = "c10_1_EnemySet_08/em1600_SpawnInfo_Boss", name = "Warp" })), false)
ok("the baby at a cabinet", F(s({ id = "c02_3_EnemySet_DummyRose/em1380_SpawnInfo#2", name = "Search" })), false)
ok("a daughter in the cold", F(s({ id = "c02_1/em1260_SpawnInfo", name = "Freeze" })), false)
ok("her own walk or stance", F(s({ name = "NormalToSpider" })), false)
ok("not a boss: left alone", F(s({ id = "c01_1/em1280_SpawnInfo", name = "RushAttack" })), false)
ok("she only waits", F(s({ idle = true })), false)
ok("a scene or a grab holds her", F(s({ held = true })), false)
ok("over already", F(s({ ended = true })), false)
ok("dead", F(s({ dead = true })), false)
for _, m in ipairs({ "Dead", "ExternalEventAction", "GrappleDown", "FinalAttackCharge", "FlySmallDown", "WaitAppear" }) do ok(m .. " is the story's", F(s({ name = m })), false) end
ok("no timer read", (function() local r = s() r.active = nil return F(r) end)(), false)
return #bad == 0 and "PASS " .. n .. " checks" or "FAIL " .. table.concat(bad, "; ")
