-- t_join_hostchapter.lua (bot test, review 2026-11-29 I1 and I7): a joiner keeps the host's chapter up to date while
-- it is behind / ahead / catching up, never finishes (and never goes to the host's side) in another chapter, asks the
-- host where it is now and then, and reads the scene's chapter at most twice a second. Drives coop8_join_step and
-- coop8_join_on_event directly with a made-up state; sends and the warp are caught, the state is put back.
-- Prints "TJH PASS" or "TJH FAIL: ...".
local J = coop8_join_state
if type(coop8_join_step) ~= "function" or type(coop8_join_on_event) ~= "function" then
    return "TJH FAIL: coop8_join_step / coop8_join_on_event missing"
end
local keep = { role = J.role, phase = J.phase, host_chapter = J.host_chapter, t = J.t, quiet_t = J.quiet_t, rounds = J.rounds,
    step_t = J.step_t, where_t = J.where_t, ask_t = J.ask_t, apart_t = J.apart_t or false }
local real_send, real_go, real_ch = coop8_send_event, coop8_go_to_friend, coop8_current_chapter
local sent, warped, reads = {}, 0, 0
local bad = {}
local ok, err = pcall(function()
    coop8_send_event = function(t) sent[#sent + 1] = t end
    coop8_go_to_friend = function() warped = warped + 1 return true end
    coop8_current_chapter = function() reads = reads + 1 return "Chapter2_1" end
    local now = os.clock() + 1000
    -- 1. the host's chapter change reaches a joiner that is ahead
    J.role, J.phase, J.host_chapter = "joiner", "ahead", "Chapter1"
    coop8_join_on_event("chapter Chapter1 Chapter2_1")
    if J.host_chapter ~= "Chapter2_1" then bad[#bad + 1] = "host_chapter " .. tostring(J.host_chapter) .. " after the host's chapter change" end
    -- 2. catching up ("story") but the host has moved on: no finish, no warp, decide again
    J.role, J.phase, J.host_chapter, J.t, J.quiet_t, J.step_t = "joiner", "story", "Chapter3", now - 5000, now - 5000, nil
    coop8_join_step(now)
    if J.role ~= "joiner" then bad[#bad + 1] = "finished in another chapter (role " .. tostring(J.role) .. ")" end
    if warped > 0 then bad[#bad + 1] = "warped to the host in another chapter" end
    for _, t in ipairs(sent) do if t == "joindone" then bad[#bad + 1] = "sent joindone" end end
    -- 3. behind: asks the host where it is, now and then (not every step)
    J.role, J.phase, J.host_chapter, J.step_t, J.where_t = "joiner", "behind", "Chapter3", nil, nil
    sent = {}
    for k = 0, 50 do coop8_join_step(now + 100 + k * 0.5) end            -- 25 s of steps
    local asks = 0
    for _, t in ipairs(sent) do if t == "joinwhere" then asks = asks + 1 end end
    if asks < 1 or asks > 2 then bad[#bad + 1] = "asked where the host is " .. asks .. " times in 25 s (want 1-2)" end
    -- 4. at most 2 chapter reads a second (each is a scene-wide search)
    J.phase, J.step_t = "behind", nil
    reads = 0
    for k = 0, 60 do coop8_join_step(now + 200 + k / 60) end               -- one second of frames
    if reads > 3 then bad[#bad + 1] = reads .. " chapter reads in one second of frames (want <= 3)" end
    -- 5. (2026-12-22) both went on to the next chapter, the friend 2 s earlier: not told "your friend is in a later
    --    chapter, load the host's world" until it has lasted 20 s with no scene running here; a first join is told at once
    local real_scene, scene = coop8_event_running, false
    coop8_event_running = function() return scene end
    local function step(t) J.step_t = nil coop8_join_step(t) end
    J.role, J.phase, J.host_chapter, J.t, J.quiet_t = "joiner", "story", "Chapter3", now, nil
    sent = {}
    step(now + 300) step(now + 301)
    if J.phase ~= "wait_chapter" then bad[#bad + 1] = "told apart at once (" .. tostring(J.phase) .. ")" end
    scene = true step(now + 330) scene = false step(now + 340)
    if J.phase ~= "wait_chapter" then bad[#bad + 1] = "told apart 10 s after our scene (" .. tostring(J.phase) .. ")" end
    step(now + 351)
    if J.phase ~= "behind" then bad[#bad + 1] = "not told apart after 21 s (" .. tostring(J.phase) .. ")" end
    J.phase, J.apart_t = "wait_chapter", nil
    step(now + 400)
    if J.phase ~= "behind" then bad[#bad + 1] = "a first join isn't told at once (" .. tostring(J.phase) .. ")" end
    coop8_event_running = real_scene
end)
coop8_send_event, coop8_go_to_friend, coop8_current_chapter = real_send, real_go, real_ch
for k, v in pairs(keep) do J[k] = v end
J.apart_t = J.apart_t or nil
if not ok then return "TJH FAIL: error " .. tostring(err) end
return #bad == 0 and "TJH PASS" or ("TJH FAIL: " .. table.concat(bad, "; "))
