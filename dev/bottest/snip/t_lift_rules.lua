-- t_lift_rules.lua (dev test, pure): a lift taken together (coop8_lift.lua)
local inside, takes = coop8_lift_inside, coop8_lift_takes
if not (inside and takes and coop8_lift_on_press) then return "FAIL coop8_lift_* missing" end
local out, bad = {}, 0
local function check(what, got, want)
    if got ~= want then bad = bad + 1 end
    out[#out + 1] = (got == want and "PASS " or "FAIL ") .. what .. ": " .. tostring(got)
end
check("in the car", inside(0.4, 0.1, -0.2), true) check("in its corner", inside(1.2, 0, 1.2), true)
check("outside its door", inside(3.2, 0.1, 0), false) check("a floor below", inside(0.2, -5, 0.2), false) check("on its roof", inside(0.2, 3.1, 0), false)
-- House Beneviento's car is turned by -115 degrees: a player its scene put just outside the door counted as in it, and it left without them
local HB = { x0 = -1.92, x1 = 1.03, z0 = -1.03, z1 = 1.16 } local function hb(x, z) return inside(x + 282.13, 0, z + 3.22, math.rad(-115), HB) end
check("in the turned car", hb(-282.4, -3.2), true) check("at its button", hb(-282.39, -3.87), true) check("where the scene leaves us", hb(-281.82, -3.69), true)
check("by its far wall, past the square", inside(math.cos(math.rad(-115)) * -1.55 + math.sin(math.rad(-115)) * 0.6, 0, -math.sin(math.rad(-115)) * -1.55 + math.cos(math.rad(-115)) * 0.6, math.rad(-115), HB), true)
check("just outside its door", hb(-283.68, -4.01), false) check("before it", hb(-284.3, -5.0), false)
-- the factory's goods lift is 10 x 9 m, its buttons 4.4 m from its middle: nobody ever counted as in it (2026-12-30)
local TB = { x0 = -4.76, x1 = 5.03, z0 = -4.59, z1 = 4.59 } local function tb(x, z) return inside(x + 258.49, 0, z - 240.76, math.rad(-170), TB) end
check("at the goods lift's button", tb(-256.84, 244.87 - 0.6), true) check("in its far corner", tb(-261.6, 237.6), true) check("before its gate", tb(-265.2, 241.7), false)
-- and its own object goes up and down with it: in the friend's game it can have another height, so another id
local find = coop8_lift_find or function() end
local LS = { ["PropsElevatorController@-258.5,-133.5,240.8"] = 1, ["PropsElevatorController@-248.4,-69.7,281.3"] = 2 }
check("the same height", find(LS, "PropsElevatorController@-258.5,-133.5,240.8"), 1) check("at another floor over there", find(LS, "PropsElevatorController@-258.5,-100.4,240.8"), 1)
check("no such lift here", find(LS, "PropsElevatorController@-6.5,-45.3,240.0"), nil) check("a hair off", find(LS, "PropsElevatorController@-258.4,-100.4,240.8"), 1)
check("a box that can't be a car's is no help", inside(1.2, 0, 1.2, 0, { x0 = -0.2, x1 = 0.2, z0 = -0.2, z1 = 0.2 }), true) check("nor one beside it", inside(0, 0, 0, 0, { x0 = 2, x1 = 5, z0 = -1, z1 = 1 }), true)
check("a friend's press, both in the car", takes("InteractCheck", true, true), true)
check("we're not in it: ours stays for us", takes("InteractCheck", false, true), false)
check("our car is under way already", takes("AllOff", true, true), false)
check("in a load", takes("InteractCheck", true, false), false)
-- a friend's state of a lift's own parts (2026-12-29, two bots at Beneviento's lift: the friend's "AllOff" for the call button came while our own
-- press was still running, our car never came down, and our button stayed off: shut in with the baby for good)
local part = coop8_lift_part_takes
if not part then return "FAIL coop8_lift_part_takes missing" end
--                       part, ours, friend's, where our car stands, the button's place
check("their button off while ours is pressed", part("button", "InteractOff", "AllOff", "ElvMove_To_1F_End", "ElvMove_To_B1"), false)
check("their button off, ours free", part("button", "InteractCheck", "AllOff", "ElvMove_To_1F_End", "ElvMove_To_B1"), false)
check("their button pressed, ours free", part("button", "InteractCheck", "InteractEnd", "ElvMove_To_1F_End", "ElvMove_To_B1"), false)
check("their shaft door open", part("door", "CloseEnd", "OpenEnd", "ElvMove_To_1F_End", "ElvMove_To_B1"), false)
check("their button on, ours off, our car elsewhere", part("button", "AllOff", "InteractCheck", "ElvMove_To_1F_End", "ElvMove_To_B1"), true)
check("the same, ours loaded so", part("button", "AllOff", "InteractCheck", "ElvMove_To_1F_FromSave", "ElvMove_To_B1"), true)
check("their button on, our car stands there", part("button", "AllOff", "InteractCheck", "ElvMove_To_B1_End", "ElvMove_To_B1"), false)
check("their button on, our car is under way", part("button", "AllOff", "InteractCheck", "ElvMove_To_1F", "ElvMove_To_B1"), false)
check("their button on, our car not known", part("button", "AllOff", "InteractCheck", nil, "ElvMove_To_B1"), false)
check("no part of a lift", part(nil, "Close", "Open", nil, nil), true)
-- House Beneviento's lift leaves the closing of its doors to the escape scene (its progress at 2). A friend who escaped alone took the story past
-- that scene: our doors never closed and our car never left (2026-12-29, two bots)
local over = coop8_lift_scene_over
if not over then return "FAIL coop8_lift_scene_over missing" end
local EV04 = "app.PropsElevatorController_Ev04"
check("the scene is still to come", over(EV04, 2, 1500), false) check("the friend is out, we're not", over(EV04, 2, 1550), true)
check("later still", over(EV04, 2, 1700), true) check("before the fuse", over(EV04, 0, 1550), false)
check("another lift", over("app.PropsElevatorController", 2, 1550), false) check("no such story here", over(EV04, 2, nil), false)
-- both in the car at the escape, one of them presses (2026-12-30, two bots): the friend's lift was still waiting for the escape scene, took no notice
-- of the press, and stood at the bottom with its doors open while the other rode up. Their press is held till the scene is over there too
local held = coop8_lift_held
if not held then return "FAIL coop8_lift_held missing" end
check("a press before the scene is held", coop8_lift_scene_waits(EV04, 2, 1500), true) check("after it: at once", coop8_lift_scene_waits(EV04, 2, 1550), false)
check("another lift: at once", coop8_lift_scene_waits("app.PropsElevatorController", 2, 1500), false) check("no story read (it reads empty for a frame now and then): held", coop8_lift_scene_waits(EV04, 2, nil), true)
check("not at the escape: at once", coop8_lift_scene_waits(EV04, 0, 1500), false)
check("held: the story isn't there", held(5, true, false, true), "wait") check("held: the scene is on", held(5, false, true, nil), "wait")
check("held: over, still in the car", held(20, false, false, true), "press") check("held: over, stepped out", held(20, false, false, false), "drop")
check("held: over for a moment only (the second scene is about to start)", held(20, false, false, true, 0.4), "wait") check("held: over for good", held(20, false, false, true, 2.1), "press")
check("held for ever: no", held(121, true, false, true), "drop")
-- the buttons aren't all alike (2026-12-30, bots): Beneviento's goes InteractCheck -> PlaySwitchSE -> InteractOff and has no InteractEnd; set to that, nothing happened
local pressed = coop8_lift_pressed
if not pressed then return "FAIL coop8_lift_pressed missing" end
check("a button with an end", pressed({ InteractCheck = true, InteractEnd = true, AllOff = true }), "InteractEnd")
check("Beneviento's", pressed({ InteractCheck = true, PlaySwitchSE = true, InteractOff = true, AllOff = true }), "PlaySwitchSE")
check("one without either", pressed({ InteractCheck = true, AllOff = true }), nil)
-- a press between the two halves of the escape is lost, and the button stays off with the car down (2026-12-30, bots): the held press counts by where the car stands
local at, goes = coop8_lift_at, coop8_lift_goes
if not at or not goes then return "FAIL coop8_lift_at / coop8_lift_goes missing" end
check("the car stands", at("ElvMove_To_B1_End"), "ElvMove_To_B1") check("from a save", at("ElvMove_To_1F_FromSave"), "ElvMove_To_1F")
check("it moves", at("ElvMove_To_1F"), nil) check("no node", at(nil), nil)
local UP, DOWN = "ElvMove_To_1F", "ElvMove_To_B1"
check("held: still down", held(20, false, false, true, 3, DOWN, UP), "press")
check("held: up already", held(20, false, false, true, 3, UP, UP), "drop")
check("held: up already, its progress still 2", held(20, true, false, true, 3, UP, UP), "drop")
check("held: on its way", held(20, false, false, true, 3, nil, UP), "wait")
check("a live button", goes("InteractCheck", true, false, DOWN, UP), true) check("off, a press just now", goes("AllOff", true, false, DOWN, UP), false)
check("off, held through the scenes", goes("AllOff", true, true, DOWN, UP), true) check("off, held, up already", goes("AllOff", true, true, UP, UP), false)
check("off, held, moving", goes("AllOff", true, true, nil, UP), false) check("not in it", goes("AllOff", false, true, DOWN, UP), false)
-- a dead button can't be pressed again: such a press waits for them to step back in, however long (review 2026-12-30)
check("dead, stepped out: waits", held(20, false, false, false, 3, DOWN, UP, true), "wait") check("dead, for long", held(500, false, false, false, 3, DOWN, UP, true), "wait")
check("dead, back in", held(500, false, false, true, 3, DOWN, UP, true), "press") check("dead, up already", held(500, false, false, false, 3, UP, UP, true), "drop")
check("live, stepped out", held(20, false, false, false, 3, DOWN, UP, false), "drop") check("live, for ever: no", held(121, false, false, false, 3, DOWN, UP, false), "drop")
-- a friend presses as well: our own dead press stays ours, or it was dropped as we stepped out, and the car stood there for good (review 2026-12-30)
local hold = coop8_lift_hold or function() return {} end
check("a friend's press", hold(nil, "e", UP, 5).ours, nil) check("a friend's press over ours", hold({ id = "e", place = UP, t = 1, ours = true }, "e", UP, 5).ours, true)
check("... its time is the new one", hold({ id = "e", place = UP, t = 1, ours = true }, "e", UP, 5).t, 5)
check("ours was for elsewhere", hold({ id = "e", place = DOWN, t = 1, ours = true }, "e", UP, 5).ours, nil)
check("ours was another lift's", hold({ id = "f", place = UP, t = 1, ours = true }, "e", UP, 5).ours, nil)
return (bad == 0 and "PASS all" or "FAIL " .. bad) .. string.char(10) .. table.concat(out, string.char(10))
