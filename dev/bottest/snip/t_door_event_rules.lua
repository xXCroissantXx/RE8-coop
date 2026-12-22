-- t_door_event_rules.lua (dev test, pure): a door with a scripted opening (the first village house's slow push,
-- sm81_051_WoodDoor_00_Door_EventOpen4) is shared, though its event carries our player through (owner 2026-12-21: "the
-- first door you open in the village seems to be really scrippted and isn't fully sync'd"):
--   * its logic's End goes to the friend - a door left open is no passage, nobody is left on the wrong side;
--   * its drawn leaf (the set model under the door that carries the event) is a prop whose motion state is shared,
--     so the leaf opens in the friend's game while our player pushes it.
local decide, leaf = coop8_gimmicks_logic_decide, coop8_gimmicks_door_leaf
if not decide then return "FAIL coop8_gimmicks_logic_decide missing" end
if not leaf then return "FAIL coop8_gimmicks_door_leaf missing" end
local out, bad = {}, 0
local function check(what, got, want)
    if got ~= want then bad = bad + 1 end
    out[#out + 1] = string.format("%s %s: %s (want %s)", got == want and "PASS" or "FAIL", what, tostring(got), tostring(want))
end
-- our player's event began at 0,0,0 and let go 2.9 m on (through the doorway)
local act = { t = 100, x = 0, y = 0, z = 0, ex = 2.9, ey = 0, ez = 0 }
check("a closet's back, carried 2.9 m: a passage", decide(act, "End", false, 2.9, 0, 0, 101), "passage")
check("a door, carried 2.9 m: sent", decide(act, "End", false, 2.9, 0, 0, 101, true), "send")
check("a door, our player still in its event", decide(act, "End", true, 2.9, 0, 0, 101, true), "wait")
check("a door, its event not at rest yet", decide(act, "Event", false, 2.9, 0, 0, 101, true), "wait")
check("a door nobody of ours used", decide(nil, "End", false, 0, 0, 0, 101, true), "no")
check("a door, forgotten after 60 s", decide(act, "Event", false, 0, 0, 0, 161, true), "drop")
-- the drawn leaf: a set model with an interact event, straight under a door
check("the leaf under a door", leaf("sm81_051_WoodDoor_00", true, true), true)
check("no interact event on it", leaf("sm81_051_WoodDoor_00", false, true), false)
check("not under a door", leaf("sm82_010_Closet_04", true, false), false)
check("no set model (a helper object)", leaf("InteractEvent", true, true), false)
check("a scene actor's", leaf("sm81_051_c21e131", true, true), false)
check("no name", leaf(nil, true, true), false)
return (bad == 0 and "PASS all" or ("FAIL " .. bad)) .. "\n" .. table.concat(out, "\n")
