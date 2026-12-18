-- t_door_keep.lua (dev test, audit 2026-12-18, C3): the friend's game shut a door by itself (they had walked 2-4 m
-- past it, out of its keep-open box but still "near" it, so their game sent it) while our player stood in the doorway:
-- it shut on us. A friend's shut is now left to our game while our player is at the door (our game keeps it open
-- while we're in its box and shuts it by itself once we're out).
local f = coop8_world_close_here
if not f then return "FAIL coop8_world_close_here missing" end
local CLOSED, OPEN, SHUTTING = 474011919, 3232296810, 3360157036
local bad = {}
local function want(what, got, w) if got ~= w then bad[#bad + 1] = what .. ": " .. tostring(got) end end
want("open here, we're away: shut it", f(OPEN, false), true)
want("open here, we're at it: leave it", f(OPEN, true), false)
want("already shut: nothing", f(CLOSED, false), false)
want("shutting already: nothing", f(SHUTTING, false), false)
return #bad == 0 and "PASS 4 cases" or ("FAIL " .. table.concat(bad, "; "))
