-- t_pace_zero.lua (dev, no game: ruletest.py pace t_pace_zero): a value the game hasn't filled in yet (0 while the player is set up, bots 2026-12-28) isn't
-- the game's own: nothing is written over it, so it's never kept as what to put back; a real value is; 0 where 0 is ours stays
local W, R = "water.<completeUnderWaterSpeedRate>k__BackingField", "movementParam.SprintEndFirstSpeedRate"
local bad, n = {}, 0
local function is(what, got, want) n = n + 1 if got ~= want then bad[#bad + 1] = what .. ": " .. tostring(got) .. ", want " .. tostring(want) end end
is("under water not set up yet", coop8_pace_changes({ [W] = 0.0 }, true)[W], nil)
is("under water, the game's", coop8_pace_changes({ [W] = 0.5 }, true)[W], 0.35)
is("aim not set up yet", coop8_pace_changes({ ["playerMovementConfig.AimSpeedRate"] = 0 }, true)["playerMovementConfig.AimSpeedRate"], nil)
is("sprint end, the game's", coop8_pace_changes({ [R] = 0.3 }, true)[R], 0.0)
is("sprint end, ours", coop8_pace_changes({ [R] = 0.0 }, true)[R], nil)
return #bad == 0 and "PASS " .. n .. " checks" or "FAIL " .. table.concat(bad, "; ")
