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
-- a scene held for long that the friend is past isn't played any more (2026-12-24, the walk of the cult house: two scenes of the
-- house played 11 and 8 minutes late, in the next place). (got = when it came, newer = a later scene of the friend waits too)
local stale = coop8_story_scene_stale
if not stale then bad = bad + 1 out[#out + 1] = "FAIL coop8_story_scene_stale missing" else
    for _, r in ipairs({ { "just came", 100, 101, false, false }, { "a short wait, the next one is here", 100, 140, true, false },
        { "a minute, the friend's next scene is here", 100, 161, true, true }, { "a minute, still their last scene", 100, 161, false, false },
        { "three minutes, whatever comes", 100, 281, false, true } }) do
        local got = stale(r[2], r[3], r[4])
        if got ~= r[5] then bad = bad + 1 out[#out + 1] = "FAIL stale: " .. r[1] .. ": " .. tostring(got) end
    end
end
-- how long the friend's story step waits for a scene of ours (2026-12-24: the friend drove the truck out first; our story was moved on under us
-- after 20 s, the truck didn't listen any more and we sat in the burning barn for good)
local wait = coop8_story_scene_wait
if not wait then bad = bad + 1 out[#out + 1] = "FAIL coop8_story_scene_wait missing" else
    is("a cutscene", wait({ "c21e600_00" }, true, false), 120)
    is("a cutscene, catching up as the joiner", wait({ "c21e600_00" }, true, true), 45)
    is("one you play in", wait({ "c22e999_00" }, false, false), 120)
    is("one you play in, catching up as the joiner", wait({ "c22e999_00" }, false, true), 45)
    is("the truck: till it is driven out", wait({ "c21e400_01" }, false, false), math.huge)
    is("the truck beside another scene", wait({ "c21e420_00", "c21e400_01" }, false, false), math.huge)
    is("the truck, the joiner's too", wait({ "c21e400_01" }, false, true), math.huge)
    is("names not read", wait({}, false, false), 120)
end
-- all steps waiting for one scene wait together, not one after the other (review 2026-12-24: three steps, six minutes)
local since = coop8_story_scene_since
if not since then bad = bad + 1 out[#out + 1] = "FAIL coop8_story_scene_since missing" else
    local w = {}
    for _, r in ipairs({ { "the first step", 100, "a", 100 }, { "still waiting", 101, "a", 100 }, { "the next step, the same scene", 102, "a", 100 },
        { "another scene", 103, "b", 103 }, { "the same one again much later", 900, "b", 900 } }) do
        local got = since(w, r[3], r[2])
        if got ~= r[4] then bad = bad + 1 out[#out + 1] = "FAIL " .. r[1] .. ": " .. tostring(got) end
    end
end
-- (2026-12-24, seen by the owner in the test windows) the friend starts a cutscene while our player is far off: the scene itself is loaded
-- everywhere, but not the house it plays in; its curtain and its roof never moved here. Our player goes there first, and it plays once they stand.
local function far(what, age, waiting, pulled, is_far, near, want, other)
    is("far: " .. what, f(age, true, waiting, pulled, other, age, is_far, near), want)
end
far("they are far away", 0.4, 0, false, true, nil, "pull")
far("a story step waits too", 0.4, 1, false, true, nil, "pull")
far("there, nothing under our feet yet", 0.8, 0, true, false, false, "wait")
far("standing: played", 1.6, 0, true, false, true, "play")
far("standing, the story step first", 1.6, 1, true, false, true, "wait")
far("we can't be moved (they fall): played after 4 s", 4.1, 0, false, true, nil, "play")
far("another chapter: never moved", 0.4, 0, false, true, nil, "play", true)
local near, step = coop8_story_scene_near, coop8_story_step_scene_wait
if not near or not step then bad = bad + 1 out[#out + 1] = "FAIL coop8_story_scene_near / coop8_story_step_scene_wait missing" else
    is("just moved, the old ground still read", near(0.2, true), false)
    is("a second on, standing", near(1.1, true), true)
    is("a second on, in the air", near(1.1, false), false)
    is("no ground after 4 s: a long way (187 m) takes longer", near(4.1, false), false)
    is("no ground after 8 s: go on", near(8.1, false), true)
    is("step: they are beside us", step(0.1, false, nil), false)
    is("step: far away, their scene may come yet", step(0.5, true, nil), true)
    is("step: far away, no scene came", step(1.1, true, nil), false)
    is("step: their scene is here, we aren't there yet", step(2.0, true, false), true)
    is("step: ... beside them now, no ground yet", step(2.0, false, false), true)
    is("step: we stand there", step(2.0, false, true), false)
    is("step: a long way", step(8.5, true, false), true)
    is("step: never for good", step(11.1, true, false), false)
end
-- (review 2026-12-24) far: only to a friend who is in the scene now (they may have walked on, to a fight), never out of a mech or boat or while down
local isfar, hop, ready, share = coop8_story_scene_far, coop8_story_scene_hop, coop8_story_scene_ready, coop8_story_scene_mine
if not (isfar and hop and ready and share) then bad = bad + 1 out[#out + 1] = "FAIL coop8_story_scene_far / _hop / _ready / _mine missing" else
    is("40 m, in their scene", isfar(40, true, false), true)
    is("10 m, in their scene", isfar(10, true, false), false)
    is("40 m, their scene is over", isfar(40, false, false), false)
    is("40 m, we sit in the mech", isfar(40, true, true), false)
    is("where they are isn't known", isfar(nil, true, false), false)
    local p = { t = 100 }
    is("the story's wait counts from its last step", hop(p, 104, nil, 102), 2)
    is("moved, not there yet", hop(p, 107, false, 102), 5)
    is("there after 7.5 s: counted from now, so the step still goes first", hop(p, 107.5, true, 102), 0)
    is("2 s later", hop(p, 109.5, true, 102), 2)
    is("ready", ready(true, true, false, false), true)
    is("a scene of ours runs", ready(true, true, true, false), false)
    is("in handcuffs: our own chase first", ready(true, true, false, true), false)
    is("Rose asleep in her crib is each player's own", share("c10e050_01"), true)
    is("... her other half", share("c10e050_02"), true)
    is("the dinner is shared", share("c10e200_01"), false)
end
return (bad == 0 and "PASS all" or ("FAIL " .. bad)) .. "\n" .. table.concat(out, "\n")
