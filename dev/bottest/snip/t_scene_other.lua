-- t_scene_other.lua (bot test, review 2026-11-29 I2): which of the friend's scenes count as another chapter's (those
-- are dropped, never pulled). Pure; any copy. Prints "TSO PASS" or "TSO FAIL: ...".
local cases = {
    { "c10e001_00", "Chapter1", false },     -- Chapter 1's scenes are c10e...: ours (the old rule said another chapter)
    { "c10e050_00", "Chapter1", false },
    { "c22e201_00", "Chapter2_2", false },
    { "c21e000_01", "Chapter2_1", false },
    { "c22e201_00", "Chapter2_1", true },
    { "c30e100_00", "Chapter2_2", true },
    { "c10e050_00", "Chapter2_1", true },
    { "c20e000_00", "Chapter2_3", false },   -- B = 0: a scene of the whole chapter
    { "c10e001_00", nil, false },            -- our chapter unknown (loading): never "another chapter"
    { "notascene", "Chapter1", false },
}
local old = {}
for _, c in ipairs(cases) do
    local a, b = tostring(c[1]):match("^c(%d)(%d)e")
    local scene_ch = a and ("Chapter" .. a .. "_" .. b) or nil
    local mine = c[2]
    old[#old + 1] = tostring(scene_ch ~= nil and mine ~= nil and scene_ch ~= mine and scene_ch ~= mine:match("^(Chapter%d+)"))
end
local f = coop8_story_scene_other_chapter
if type(f) ~= "function" then return "TSO FAIL: coop8_story_scene_other_chapter missing (old rule: " .. table.concat(old, " ") .. ")" end
local bad = {}
for _, c in ipairs(cases) do
    local got = f(c[1], c[2])
    if got ~= c[3] then bad[#bad + 1] = c[1] .. "/" .. tostring(c[2]) .. " -> " .. tostring(got) end
end
return #bad == 0 and ("TSO PASS (" .. #cases .. " cases)") or ("TSO FAIL: " .. table.concat(bad, ", "))
