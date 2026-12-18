-- t_down_legs.lua (dev test, audit 2026-12-18, A3): while the friend is down, their body's pose is the revive script's
-- (the fall, then sitting held on a frame); the friend's own "wlegs" lines (their game playing the same clips) took
-- that hold off and the body played the get-up clip for up to a second.
local R = coop8_revive
if not (R and coop8_ghost_legs) then return "SKIP coop8_revive / coop8_ghost_legs not here" end
local real, calls = coop8_ghost_legs, {}
local was = R.friend_down
coop8_ghost_legs = function(...) calls[#calls + 1] = { ... } return true end
local function send(t) for _, h in ipairs(coop8_event_handlers or {}) do pcall(h, t) end end
R.friend_down = true
send("wlegs 305 0 4 1 1") send("wlegs -")
local while_down = #calls
R.friend_down = false
send("wlegs 305 0 4 1 1")
local when_up = #calls - while_down
coop8_ghost_legs, R.friend_down = real, was
real(nil)
if while_down ~= 0 then return "FAIL the friend's wlegs taken while they're down (" .. while_down .. ")" end
if when_up ~= 1 then return "FAIL the friend's wlegs not taken when up (" .. when_up .. ")" end
return "PASS kept while down, taken when up"
