-- t_flow_order.lua (dev test, playtest 2026-12-05, the farmhouse: Elena never came out in the owner's game, and its
-- cutscene waited). The friend's game walked into c02_1_Main 800's trigger: Main went 800 -> 900 -> 1000 in a frame, and
-- node 900's AdvanceProgressiveNumberTarget moved c02_1_CultHouse 0 -> 50. Both steps came over together, the farmhouse
-- first. The owner's game moved its CultHouse 0 -> 50 on the friend's word, then Main 800 -> 900, whose own
-- AdvanceProgressiveNumberTarget moved CultHouse again, 50 -> 100 in 0.8 s: node 50 (where the villagers come out)
-- was cut short. The "...Main" flows are the ones whose nodes move other flows (c02_1_Main 600 / 900, c02_1_BarnMain
-- 270 / 280 in Chapter2_1), so a waiting Main step that came with another flow's step goes first.
local pick = coop8_story_pick_pending
if not pick then return "FAIL coop8_story_pick_pending missing" end
local function L(...) local t = {} for i, v in ipairs({ ... }) do t[i] = { name = v[1], node = v[2], t = v[3], t0 = v[3] } end return t end
local cases = {
    { "farmhouse then village, together", L({ "c02_1_CultHouse", "50", 10.0 }, { "c02_1_Main", "1000", 10.0 }), 2 },
    { "village then farmhouse", L({ "c02_1_Main", "1000", 10.0 }, { "c02_1_CultHouse", "50", 10.0 }), 1 },
    { "village 10 s later (not together)", L({ "c02_1_CultHouse", "50", 10.0 }, { "c02_1_Main", "1000", 20.0 }), 1 },
    { "barn houses, then the barn's main", L({ "c02_1_BarnFirstHouse", "200", 5.0 }, { "c02_1_CultHouse", "50", 5.1 }, { "c02_1_BarnMain", "280", 5.5 }), 3 },
    { "the same flow's next step", L({ "c02_1_CultHouse", "50", 5.0 }, { "c02_1_CultHouse", "100", 5.0 }), 1 },
    { "one step", L({ "c02_1_CultHouse", "50", 5.0 }), 1 },
}
local bad = {}
for _, c in ipairs(cases) do
    local got = pick(c[2])
    if got ~= c[3] then bad[#bad + 1] = c[1] .. ": " .. tostring(got) .. " (want " .. c[3] .. ")" end
end
if #bad > 0 then return "FAIL " .. table.concat(bad, "; ") end
return "PASS " .. #cases .. " cases: a Main step that came with another flow's step goes first"
