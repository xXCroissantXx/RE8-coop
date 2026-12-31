-- t_story_lock_rules.lua (dev test, pure): a story step that gives the player's control back isn't left before it has (bots 2026-12-30: Rose's
-- c10_2_2_Main 350 took it, 370 gives it back half a second in; the friend was further, 370 was pushed on at once: she never moved again)
local w, r = coop8_story_lock_wait, coop8_story_lock_free
if not (w and r) then return "FAIL coop8_story_lock_wait / coop8_story_lock_free missing" end
local bad = {}
local function ok(what, got, want) if got ~= want then bad[#bad + 1] = what .. ": " .. tostring(got) end end
local on, off, done = { back = true, node = "x", on = true }, { back = true, node = "", on = false }, { back = true, node = "End", on = true }
ok("control ours: goes on at once", w(false, 0, { on }), false)
ok("taken, just come to the step (its folder may not be there yet)", w(true, 0.2, {}), true)
ok("taken, the step gives nothing back", w(true, 1.6, {}), false)
ok("taken, the step's giving back is under way", w(true, 3, { on }), true)
ok("taken, it never begins", w(true, 3, { off }), false)
ok("taken, it is over", w(true, 3, { done }), false)
ok("the step that takes it isn't waited for", w(true, 3, { { back = false, node = "x", on = true } }), false)
ok("not for good", w(true, 13, { on }), false)
-- (230: control back by a player's action 2 s in, the puzzle it switches on after that: B was moved on at 1.6 s and it stayed off)
local act, idle = { player = true, node = "new state A48790AC", on = true }, { player = true, node = "", on = true }
ok("a step that works on our player is under way", w(true, 3, { act }), true)
ok("control back already, the rest of it still to come", w(false, 3, { act }, true), true)
ok("... it is over", w(false, 3, { { player = true, node = "End", on = true } }, true), false)
ok("... it never took our control: a wait for a press or a place, not waited for", w(false, 3, { act }, false), false)
ok("... not begun", w(true, 3, { idle }), false)
ok("... not for good", w(false, 13, { act }, true), false)
ok("given back by hand: not while such a step is at work", r(true, true, false, 6, { act }), false)
ok("... but it may be waiting for something: in the end", r(true, true, false, 13, { act }), true)
-- free(taken, we pushed the story on meanwhile, a scene runs or we're down, s since the last push, the step's trees)
ok("pushed on past it: given back", r(true, true, false, 6, {}), true)
ok("the game's own doing: left alone", r(true, false, false, 60, {}), false)
ok("a scene has us", r(true, true, true, 6, {}), false)
ok("a moment yet", r(true, true, false, 2, {}), false)
ok("this step is giving it back", r(true, true, false, 6, { on }), false)
ok("ours already", r(false, true, false, 6, {}), false)
-- the 5 s count from the first push out of a step: noted again at every look (4 a second) they never passed while the push did nothing (review 2026-12-30)
local note = coop8_story_lock_note or function() end
local k = {}
note(k, "c_Main", "350", 10) ok("noted", k.pushed == "c_Main" and k.t, 10)
note(k, "c_Main", "350", 14) ok("the same step again: still counting", k.t, 10)
note(k, "c_Main", "370", 15) ok("another step: from now", k.t, 15)
note(k, "c_Side", "370", 17) ok("another flow: from now", k.pushed == "c_Side" and k.t, 17)
k.pushed = nil note(k, "c_Side", "370", 30) ok("given back, taken again: from now", k.pushed == "c_Side" and k.t, 30)
return #bad == 0 and "PASS all" or "FAIL " .. table.concat(bad, "; ")
