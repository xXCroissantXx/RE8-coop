-- t_shelf_rules.lua (dev only): a shelf pushed before a door by one player (coop8_gimmicks.lua): the friend's copy goes to its end, their player isn't taken along; the newest move wins
local n, bad = 0, {}
local function ok(what, v) n = n + 1 if not v then bad[#bad + 1] = what end end
local node, newer, moved = coop8_gimmicks_shelf_node, coop8_gimmicks_shelf_newer, coop8_gimmicks_shelf_moved
ok("the rules are there", node and newer and moved)
if node and newer and moved then
    local S = { HoldSuccessCheck = false, Event = true, End = false, Revert = false, RevertEvent = true, RevertEnd = false, BreakAfter = false }
    ok("pushed there, ours still aside: our copy goes to its end", node(S, "HoldSuccessCheck", true) == "End")
    ok("pushed there, ours in its own push: left to it", node(S, "Event", true) == "-" and node(S, "End", true) == "-")
    ok("pushed there, ours pushed already", node(S, "Revert", true) == "-")
    ok("pushed there, ours just being pulled back: after that", node(S, "RevertEvent", true) == "wait" and node(S, "RevertEnd", true) == "wait")
    ok("pulled back there, ours pushed", node(S, "Revert", false) == "RevertEnd")
    ok("pulled back there, ours aside already", node(S, "HoldSuccessCheck", false) == "-")
    ok("pulled back there, ours being pulled by us", node(S, "RevertEvent", false) == "-" and node(S, "RevertEnd", false) == "-")
    ok("pulled back there, ours just being pushed: after that", node(S, "Event", false) == "wait" and node(S, "End", false) == "wait")
    ok("broken: nothing to do", node(S, "BreakAfter", true) == "-" and node(S, "BreakAfter", false) == "-")
    ok("its logic just loaded, not at rest yet: later", node(S, "Branch", false) == "wait" and node(S, nil, true) == "wait" and node(S, "", true) == "wait")
    local one = { HoldSuccessCheck = false, Event = true, End = false }
    ok("a shelf that can't be pulled back: pushed", node(one, "HoldSuccessCheck", true) == "End")
    ok("a shelf that can't be pulled back: never back", node(one, "End", false) == "-")
    ok("no shelf (its event takes no player): the game's own way", node({ HoldSuccessCheck = false, Event = false, End = false }, "HoldSuccessCheck", true) == nil)
    ok("no shelf (a fire point: no tree)", node({}, nil, true) == nil)
    ok("a newer move of the friend's: taken", newer(2, false, 1, true) == true and newer(3, true, 1, true) == true)
    ok("an older one (their re-sync while the link was down for our pull back): not", newer(0, true, 1, false) == false and newer(1, true, 2, false) == false)
    ok("both at once, one each way: pushed, in both games", newer(2, true, 2, false) == true and newer(2, false, 2, true) == false)
    ok("the same move told again: nothing", newer(2, true, 2, true) == false and newer(2, false, 2, false) == false)
    ok("our player moved it", moved(true, false, nil) == true and moved(false, true, nil) == true)
    ok("nothing moved, or the first look", moved(true, true, nil) == false and moved(nil, true, nil) == false)
    ok("the friend's was put on ours a moment ago: looked at again later, not forgotten", moved(true, false, 1.0) == false and moved(true, false, 3.5) == true)
end
do      -- a shelf's place is part of its id, and a broken one's pieces move it (bots 2026-12-30, the reservoir's: it broke in one game, the other never heard)
    local at = coop8_gimmicks_shelf_id
    if not at then return "FAIL no coop8_gimmicks_shelf_id" end
    local S1, S2 = "sm83_219_Shelf_00_MoveBreak_01@18.7,-68.8,215.1", "sm83_219_Shelf_00_MoveBreak_01@19.0,-68.8,213.7"
    ok("first seen: by its place", at(nil, {}, {}, S1) == S1)
    ok("moved: still by its first place", at(S1, {}, {}, S2) == S1)
    ok("another object at that address: its own", at("sm83_219_Shelf_00_MoveBreak@-25.9,-45.2,170.2", {}, {}, S2) == S2)
    ok("the same name far off: its own", at("sm83_219_Shelf_00_MoveBreak_01@48.7,-68.8,215.1", {}, {}, S2) == S2)
    ok("loaded again where it had moved to: the one we know", at(nil, { [S1] = {} }, {}, S2) == S1)
    ok("but not one that is there itself", at(nil, { [S1] = {} }, { [S1] = {} }, S2) == S2)
end
do      -- the first look at a shelf comes 3 s after it loaded: a push in between was taken for how it was found, and the friend never heard (t_shelf.py restart, 2026-12-30)
    local found = coop8_gimmicks_shelf_found
    if not found then return "FAIL no coop8_gimmicks_shelf_found" end
    ok("never moved, or pushed as it was found", found(nil, false, nil, 3) == "found" and found(nil, true, nil, 3) == "found")
    ok("as we know it", found({ n = 2, pushed = true }, true, nil, 3) == "found")
    ok("loaded as it was before the last move: put right", found({ n = 2, pushed = true }, false, nil, 3) == "behind" and found({ n = 2, pushed = true }, false, 9, 3) == "behind")
    ok("our player pushed it since it loaded: their move", found(nil, true, 2, 3) == "ours" and found({ n = 0, pushed = false }, true, 2, 3) == "ours")
    ok("our player pulled it back since", found({ n = 1, pushed = true }, false, 1, 3) == "ours")
    ok("pressed, and it is as we knew it: nothing", found({ n = 1, pushed = true }, true, 1, 3) == "found")
    ok("pressed, never known, not pushed: nothing", found(nil, false, 1, 3) == "found")
end
return #bad == 0 and "PASS " .. n .. " checks" or "FAIL " .. table.concat(bad, "; ")
