-- t_ch3122_names.lua (pure dev test, 2026-12-27): the short chapter between Chris's and the last one (Chapter3_122, flow c03_122_Main, scenes
-- c32e101_..) had no name here: a friend still in it was taken into the last chapter's first scene, with its map not loaded, and stayed behind for good.
local bad, n = {}, 0
local function eq(what, got, want) n = n + 1 if got ~= want then bad[#bad + 1] = what .. ": " .. tostring(got) .. ", want " .. tostring(want) end end
eq("its flow", coop8_flow_chapter("c03_122_Main"), "Chapter3_122")
eq("the last one's flow", coop8_flow_chapter("c03_2_Main"), "Chapter3_2")
eq("an area's flow", coop8_flow_chapter("c02_1_BarnMain"), "Chapter2_1")
local order = { "Chapter2_7", "Chapter3_1", "Chapter3_122", "Chapter3_2", "Chapter10_1" }
for i = 2, #order do eq(order[i - 1] .. " before " .. order[i], coop8_chapter_rank(order[i - 1]) < coop8_chapter_rank(order[i]), true) end
eq("follow on", coop8_story_chapter_follow_allowed("Chapter3_122", "Chapter3_2"), true)
eq("never back", coop8_story_chapter_follow_allowed("Chapter3_2", "Chapter3_122"), false)
for _, c in ipairs({ { "c32e103_10", "Chapter3_122", true }, { "c32e150_00", "Chapter3_122", true }, { "c32e101_00", "Chapter3_122", false },
    { "c32e101_02", "Chapter3_122", false }, { "c31e800_01", "Chapter3_122", true }, { "c32e000_00", "Chapter3_122", false }, { "c32e103_10", "Chapter3_2", false }, { "c32e101_02", "Chapter3_2", true },
    { "c31e800_00", "Chapter3_1", false }, { "c32e101_00", "Chapter3_1", true }, { "c22e201_00", "Chapter2_2", false } }) do
    eq(c[1] .. " in " .. c[2], coop8_story_scene_other_chapter(c[1], c[2]), c[3])
end
eq("label", coop8_chapter_label("Chapter3_122"), "Chapter 3")
return #bad == 0 and "PASS " .. n .. " checks" or "FAIL " .. table.concat(bad, " | ")
