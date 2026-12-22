-- t_scene_rule.lua (dev test, pure): what this game does with the friend's cutscene (owner's wish 2026-11-29: every
-- cutscene pulled in for both and instant; the playtest's missing girl / sisters came from playing it before our
-- story had caught up). coop8_story_scene_action(age, loaded, steps_waiting, pulled, other_chapter, hop_age) ->
--   "wait" (too early / story still catching up / pulled, scene loading), "pull" (not loaded here: go to the friend),
--   "play", "drop" (gave up)
local f = coop8_story_scene_action
if not f then return "FAIL coop8_story_scene_action missing" end
local out, bad = {}, 0
local function check(what, age, loaded, waiting, pulled, want, other_chapter, hop_age)
    local got = f(age, loaded, waiting, pulled, other_chapter, hop_age)
    if got ~= want then bad = bad + 1 end
    out[#out + 1] = string.format("%s %s: %s (want %s)", got == want and "PASS" or "FAIL", what, tostring(got), want)
end
check("just arrived", 0.1, true, 0, false, "wait")
check("loaded, story caught up", 0.4, true, 0, false, "play")
check("loaded, 2 story steps still coming", 0.4, true, 2, false, "wait")
check("story steps still coming after 7 s: play anyway", 7, true, 2, false, "play")
-- a catch-up of several steps (review M6): the 6 s count from the last step our story made, 20 s at most
check("steps still coming, our story moved 2 s ago (12 s in)", 12, true, 2, false, "wait", false, 2)
check("steps still coming, no move for 7 s", 12, true, 2, false, "play", false, 7)
check("steps keep moving but 21 s passed: play anyway", 21, true, 2, false, "play", false, 1)
check("caught up, our story moved just now", 12, true, 0, false, "play", false, 0.5)
check("not loaded here", 0.4, false, 0, false, "pull")
check("pulled, scene still loading", 3, false, 0, true, "wait")
check("pulled, never loaded in 12 s", 12, false, 0, true, "drop")
-- a scene of another chapter (the friend is ahead): never pulled there, its map wouldn't load (no chapter jumps)
check("not loaded, another chapter's scene", 0.4, false, 0, false, "drop", true)
-- (2026-12-22) our own story first: a scene that comes while we load or while one of ours runs waits, and then a moment
-- more, so our story can start it itself (Rose's prologue: the friend's copy went in first and our story never went on)
local hold = coop8_story_scene_hold
local function is(what, got, want) if got ~= want then bad = bad + 1 end out[#out + 1] = string.format("%s %s: %s (want %s)", got == want and "PASS" or "FAIL", what, tostring(got), tostring(want)) end
if not hold then bad = bad + 1 out[#out + 1] = "FAIL coop8_story_scene_hold missing" else
    local p = { t = 10 }
    is("free: not held", hold(p, 10.1, true), false)
    is("free: its time stays", p.t, 10)
    p = { t = 10 }
    is("loading: held", hold(p, 11, false), true)
    is("still loading", hold(p, 30, false), true)
    is("just free: held a moment", hold(p, 31, true), true)
    is("a moment later: goes on", hold(p, 32.5, true), false)
    is("its time counts from then", p.t, 32.5)
    is("when it came is kept", p.got, 10)
    is("not held twice", hold(p, 32.6, true), false)
end
-- the watchdog: a scene that still changes its cut is not stuck, however long it is
local dog = coop8_story_scene_stuck
if not dog then bad = bad + 1 out[#out + 1] = "FAIL coop8_story_scene_stuck missing" else
    local w = { t = 0 }
    is("starts", dog(w, 1, "a 0"), false)
    is("119 s on the same cut", dog(w, 119, "a 0"), false)
    is("a new cut at 119.5 s", dog(w, 119.5, "a 1"), false)
    is("130 s in, cuts go on (was skipped for both)", dog(w, 130, "a 1"), false)
    is("121 s on one cut: stuck", dog(w, 240.6, "a 1"), true)
    w = { t = 0 }
    is("no cut to read: from its start", dog(w, 60, nil), false)
    is("no cut to read, 121 s", dog(w, 121, nil), true)
end
return (bad == 0 and "PASS all" or ("FAIL " .. bad)) .. "\n" .. table.concat(out, "\n")
