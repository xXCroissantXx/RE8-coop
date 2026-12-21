-- t_window_shortcut.lua (dev test, playtest 2026-12-19). The first lycan house (Chapter2_1, the radio house): a lycan
-- rips the boards off its back window during the fight, and both players climbed out through it. The house's story
-- step (c02_1_BarnFirstHouse 400) waits for a trigger just outside the FRONT door, so the siege didn't go on until
-- they walked round to the door. From the fight (250) until that trigger has fired (500), a player inside the house
-- can't climb out of a window; outside it, climbing in is as before, and so is every window once the step has moved
-- on (the game's own climb tutorial uses that back window at c02_1_BarnMain 400).
--   coop8_story_window_blocked(flows, x, y, z)     flows = coop8_story_flows() (name -> node)
local f = coop8_story_window_blocked
if not f then return "FAIL coop8_story_window_blocked missing" end
local bad, n = {}, 0
local function want(what, got, w)
    n = n + 1
    if got ~= w then bad[#bad + 1] = what .. ": " .. tostring(got) .. " (want " .. tostring(w) .. ")" end
end
local function flows(first) return { c02_1_BarnMain = "280", c02_1_BarnFirstHouse = first, c02_1_Main = "700" } end
-- inside, while the step waits for the front door
for _, st in ipairs({ "250", "300", "350", "400" }) do
    want("at the back window inside, step " .. st, f(flows(st), -30.1, -45.2, 178.9), true)
end
want("by the radio", f(flows("300"), -29.5, -45.2, 175.4), true)
want("upstairs (the 2F window)", f(flows("300"), -31.6, -41.2, 176.1), true)
want("by the front door, inside", f(flows("400"), -25.9, -45.2, 171.2), true)
-- outside: climbing in is the player's own business
want("behind the back window, outside", f(flows("300"), -30.4, -45.5, 180.9), false)
want("at the front door trigger, outside", f(flows("400"), -24.4, -45.4, 169.9), false)
want("high above the house", f(flows("300"), -30.1, -30.0, 178.9), false)
-- before the fight and after the door
want("step 100 (boards still on)", f(flows("100"), -30.1, -45.2, 178.9), false)
want("step 200", f(flows("200"), -30.1, -45.2, 178.9), false)
want("step 500 (door trigger fired)", f(flows("500"), -30.1, -45.2, 178.9), false)
-- other places and odd input
want("another chapter's flows", f({ c02_2_Main = "300" }, -30.1, -45.2, 178.9), false)
want("no flows", f(nil, -30.1, -45.2, 178.9), false)
want("a node that isn't a number", f(flows("Start"), -30.1, -45.2, 178.9), false)
want("no position", f(flows("300"), nil, nil, nil), false)
if #bad > 0 then return "FAIL window shortcut: " .. table.concat(bad, "; ") end
return "PASS window shortcut: " .. n .. " cases"
