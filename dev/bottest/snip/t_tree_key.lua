-- t_tree_key.lua (dev test, playtest 2026-12-19: "in the lantern puzzle ... I lit both and the door opened for both of
-- us but my friend can't go through"). The hidden wall (sm80_326_HideWall_00_Open, castle cellar) has two trees: its
-- animation (shared: it opened on the friend's screen) and its logic, which the puzzle drives and whose "Open" takes
-- the wall's collision away; that logic tree offers no interaction, so it wasn't shared and the friend walked into an
-- open-looking wall (their record: logic 0, ours "Open"; the world check: "no way to set it"). A prop's logic with no
-- interaction is now shared as "<id>#P" - only on a prop nobody presses (a passage, a closet's back, is pressed: each
-- player's own, as before).
--   coop8_gimmicks_tree_key(id, kind, pressed) -> the key it is shared under, or nil
local cases = {
    { "motion", false, "w" }, { "solo", false, "w" }, { "motion", true, "w" }, { "solo", true, "w" },
    { "twin_ic", true, "w#L" }, { "twin_ic", false, "w#L" },
    { "twin", false, "w#P" },          -- the hidden wall: logic, no interaction, nobody presses it
    { "twin", true, nil },             -- a passage's logic: each player's own
    { "twin_wait", false, nil },
}
if not coop8_gimmicks_tree_key then return "FAIL no coop8_gimmicks_tree_key" end
local bad = {}
for i, c in ipairs(cases) do
    local got = coop8_gimmicks_tree_key("w", c[1], c[2])
    if got ~= c[3] then bad[#bad + 1] = string.format("%s pressed=%s: %s, want %s", c[1], tostring(c[2]), tostring(got), tostring(c[3])) end
end
-- what "#P" carries: finished-looking states only, never an event (set here, an event plays on this game's player:
-- the album, 2026-11-30), and only onto a copy that still looks untouched (forward only)
--   coop8_gimmicks_p_carry(friend's state, ours or nil, ours leads nowhere by itself) -> true / false
if not coop8_gimmicks_p_carry then bad[#bad + 1] = "no coop8_gimmicks_p_carry"
else
    local pc = {
        { "Open", nil, true }, { "Open", "Closed", true }, { "Open", "Wait", true }, { "End", "Default", true },
        { "Closed", nil, false },          -- untouched-looking: nothing to carry
        { "Event", nil, false }, { "Event_Open", "Closed", false }, { "PlayerJack", nil, false },
        { "Open", "Open", false },         -- the same
        { "Closed", "Open", false },       -- never back
        { "End", "Open", false },          -- ours already done: left alone
        -- the TV in the stronghold's cell (sm80_076_VillageTV_00_Event2, bots 2026-12-24): the friend's went MessageStart -> End, ours
        -- stayed lit at MessageStart for good. Third: ours leads nowhere by itself, so only an End from outside can end it
        { "End", "MessageStart", true, true }, { "End", "MessageStart", false, false },
        { "End", "Open", true, true }, { "End", "Event_Open", false, true }, { "End", "PlayerJack", false, true },
        { "End", "End", false, true }, { "Open", "MessageStart", false, true }, { "MessageStart", "End", false, true },
    }
    for i, c in ipairs(pc) do
        local got = coop8_gimmicks_p_carry(c[1], c[2], c[4]) == true
        if got ~= c[3] then bad[#bad + 1] = string.format("carry %s onto %s: %s", c[1], tostring(c[2]), tostring(got)) end
    end
    cases[#cases + 1] = true
end
return (#bad == 0 and "PASS " .. #cases .. " cases" or "FAIL " .. table.concat(bad, "; "))
