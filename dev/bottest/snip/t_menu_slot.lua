-- t_menu_slot.lua (bot test, 2026-12-22): back at the main menu straight from Shadows of Rose the game's Continue meant HER autosave
-- (41) and said "Failed to load saved data". There, a slot of hers means the newest main-story one. The rule; the live way is
-- t_other_story.py main.
local f = coop8_coopsave_menu_slot
if type(f) ~= "function" then return "FAIL coop8_coopsave_menu_slot missing" end
local bad, n = {}, 0
local function eq(what, got, want) n = n + 1 if got ~= want then bad[#bad + 1] = what .. ": " .. tostring(got) end end
local S = { [0] = 10, [3] = 30, [5] = 20 }
eq("her autosave", f(41, S, true), 3)
eq("a typewriter save of hers", f(47, S, true), 3)
eq("her own story's load", f(41, S, false), 41)
eq("a main-story slot stays", f(5, S, true), 5)
eq("the autosave stays", f(0, S, true), 0)
eq("the game's own pick stays", f(-1, S, true), -1)
eq("no main-story save", f(41, {}, true), 41)
eq("the table not read", f(41, nil, true), 41)
return (#bad == 0 and "PASS " or "FAIL ") .. (n - #bad) .. "/" .. n .. (#bad > 0 and " | " .. table.concat(bad, " | ") or "")
