-- t_ch10_names.lua (bot test, 2026-12-22): Shadows of Rose's chapters have up to three numbers (Chapter10_2_1; flows
-- c10_2_1_Main, scenes c102e210_00). Read right, in the story's order, and never taken for the main story's. Pure.
local bad, n = {}, 0
local function eq(what, got, want)
    n = n + 1
    if got ~= want then bad[#bad + 1] = what .. ": " .. tostring(got) .. ", want " .. tostring(want) end
end
if type(coop8_flow_chapter) ~= "function" then return "FAIL coop8_flow_chapter missing" end
for flow, ch in pairs({ c01_Main = "Chapter1", c02_1_BarnMain = "Chapter2_1", c02_7_Main = "Chapter2_7", c03_122_Main = "Chapter3_122",
    c10_0_Main = "Chapter10_0", c10_1_CorePuzzle = "Chapter10_1", c10_2_1_Main = "Chapter10_2_1", c10_2_5_Main = "Chapter10_2_5",
    c10_2_Boss = "Chapter10_2", c10_10_Main = "Chapter10_10", c10_13_Main = "Chapter10_13" }) do
    eq(flow, coop8_flow_chapter(flow), ch)
end
eq("no flow", coop8_flow_chapter("Sound"), nil)
eq("nil", coop8_flow_chapter(nil), nil)
local order = { "Chapter1", "Chapter2_1", "Chapter2_7", "Chapter3", "Chapter10_0", "Chapter10_1", "Chapter10_2_1", "Chapter10_2_2", "Chapter10_2_5",
    "Chapter10_3", "Chapter10_6", "Chapter10_10", "Chapter10_13" }
for i = 2, #order do eq(order[i - 1] .. " before " .. order[i], coop8_chapter_rank(order[i - 1]) < coop8_chapter_rank(order[i]), true) end
eq("rank 2_1", coop8_chapter_rank("Chapter2_1"), 201)
eq("rank junk", coop8_chapter_rank("Chapterx"), 0)
for _, c in ipairs({ { "c101e020_00", "Chapter10_1", false }, { "c102e210_00", "Chapter10_2_5", false }, { "c102e210_00", "Chapter10_1", true },
    { "c100e000_00", "Chapter10_1", false }, { "c10e001_00", "Chapter10_1", true }, { "c101e020_00", "Chapter1", true }, { "c21e100_00", "Chapter10_2_1", true },
    { "c1010e000_00", "Chapter10_10", false }, { "c1010e000_00", "Chapter10_1", true } }) do
    eq(c[1] .. " in " .. c[2], coop8_story_scene_other_chapter(c[1], c[2]), c[3])
end
eq("other story", coop8_other_story("Chapter10_1", "Chapter2_1"), true)
eq("same story", coop8_other_story("Chapter10_1", "Chapter10_2_3"), false)
eq("main story", coop8_other_story("Chapter1", "Chapter2_1"), false)
eq("not known", coop8_other_story(nil, "Chapter10_1"), false)
eq("follow Rose from the village", coop8_story_chapter_follow_allowed("Chapter2_1", "Chapter10_1"), false)
eq("follow on in Rose", coop8_story_chapter_follow_allowed("Chapter10_1", "Chapter10_2_1"), true)
for ch, want in pairs({ Chapter1 = "Chapter 1", Chapter2_1 = "Chapter 2-1", Chapter10_1 = "Shadows of Rose 1", Chapter10_2_3 = "Shadows of Rose 2-3" }) do
    eq("label " .. ch, coop8_chapter_label(ch), want)
end
eq("label nil", coop8_chapter_label(nil), "-")
eq("label junk", coop8_chapter_label("x"), "-")
return #bad == 0 and ("PASS " .. n) or ("FAIL " .. table.concat(bad, " | "))
