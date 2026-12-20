-- t_fp_sprint.lua (dev test, playtest 2026-12-19: the first-person friend's body "wasn't moving with his legs", "the
-- speeds were still mismatched"). A first-person game sent its weapon sprint (Handgun_024_Sprint_Loop) as 2030 ReadyMove,
-- the walking upper body, over sprinting legs. A third-person game holds 2035 ReadySprintStart for the whole sprint
-- (the owner's log: 2030 -> 2035 ... -> 2036 / 2030). Clip names from both banks' catalogues (coop8_anim_catalog.txt).
local d = coop8_weapons and coop8_weapons.fp_decide
if not d then return "FAIL coop8_weapons.fp_decide missing" end
local bad, n = {}, 0
local function want(what, got, w) n = n + 1 if got ~= w then bad[#bad + 1] = what .. ": " .. tostring(got) .. " (want " .. w .. ")" end end
want("handgun sprint", (d(100, 2050, "ch01_0000_Handgun_024_Sprint_Loop_v0", 5.0)), "2035 100")
want("handgun sprint v2", (d(100, 2052, "ch01_0000_Handgun_024_Sprint_Loop_v2", 5.0)), "2035 100")
want("knife sprint", (d(30, 2050, "ch01_0000_Knife_024_Sprint_Loop_v0", 5.0)), "2035 30")
want("handgun walk stays", (d(100, 2030, "ch01_0000_Handgun_020_Walk_Loop_v0", 1.5)), "2030 100")
want("handgun jog stays", (d(100, 2003, "ch01_0000_Handgun_021_Jog_Loop", 3.0)), "2030 100")
want("knife jog stays", (d(30, 2040, "ch01_0000_Knife_021_Jog_Loop_v0", 3.0)), "2030 30")
return (#bad == 0 and "PASS " or "FAIL ") .. (n - #bad) .. "/" .. n .. (#bad > 0 and " | " .. table.concat(bad, " | ") or "")
