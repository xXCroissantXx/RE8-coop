-- coop8_story.lua: village-coop, shared story scenes. Design from Molded Together's coop_story.lua (RE7): when one
-- game starts a story scene, the others play it too. RE8 facts (NOTES.md, 2026-11-27): scenes are
-- app.GameEventSetting objects named cNNeNNN_NN; every start goes through
-- app.GameEventManager.requestPlayEventImpl(String name, Transform, Boolean, GameEventExternalParam), and
-- requesting a scene by name with (name, nil, false, nil) plays it (c10e050_00 ran 14 s on a bot).
-- v0: story scenes only (names matching c<digits>e<digits>); interact events (album, music box) are not shared yet.

local GEN = (coop8_story_gen or 0) + 1
coop8_story_gen = GEN
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
-- A list the game hands over, for Lua. About 1 call in 1000 REFramework gives the array as a plain object, without
-- get_elements (54 of 56358, bot B 2026-12-16): it used to count as an empty list. Its entries still read, one by one:
-- GetValue gives what get_elements does (numbers boxed, empty places nil; Get doesn't), and # is the whole length.
function coop8_elements(arr)
    if arr == nil then return nil end
    if arr.get_elements then return arr:get_elements() end
    local n, out = arr:call("get_Length"), {}
    for i = 0, n - 1 do out[i + 1] = arr:call("GetValue(System.Int32)", i) end
    return setmetatable(out, { __len = function() return n end })
end
-- Is an object kept from an earlier frame still there? (A load destroys them all; a call on a destroyed one is an
-- exception inside the game, get_Valid is a plain answer.)
function coop8_alive(o)
    return o ~= nil and safe(o.call, o, "get_Valid") == true
end
local ref_log = log
local function log(msg) if ref_log then pcall(ref_log.info, "[coop8_story] " .. tostring(msg)) end end

-- Friend's scenes are replayed again (2026-11-27, owner: "the world completely shared in one game"), with the guards
-- the first version lacked (it replayed c21e000_01 into a game already past it, and that scene never ended):
--   * never a scene this game has played already (any origin; `played_here`, filled by the requestPlayEventImpl hook);
--   * (2026-11-29) wherever the players are: a scene not loaded here pulls our player to the friend first, and the
--     friend's story steps still to come are applied before it plays (coop8_story_scene_action);
--   * a replayed scene standing on one cut for REPLAY_WATCHDOG s is skipped (and the friend's skip ends it anyway).
local REPLAY_FRIEND_SCENES = true
local REPLAY_WATCHDOG = 120
-- The friend's cutscenes (2026-11-29, owner: "pulled and instant for everyone"; the playtest's missing girl and two
-- of three sisters came from playing the friend's scene before our story had caught up to it):
--   wait SCENE_MIN_WAIT s (if the story step came with it, our own game starts the scene itself: then this copy is
--   dropped as played), not loaded here -> pull our player to the friend, then wait for it to load (up to
--   SCENE_LOAD_WAIT s), story steps of the friend still to apply here -> let them run first (up to SCENE_STORY_WAIT
--   s, so the people the scene needs are allowed out), then play. Pure:
-- hop_age: s since our story last moved on the friend's steps (or since the scene came, if later). The story wait
-- counts from there, SCENE_STORY_MAX at most (review M6, 2026-11-29: 6 s in all was short for a catch-up of several
-- steps, and the people the scene needs could still be missing). nil: the same as age.
local SCENE_MIN_WAIT, SCENE_STORY_WAIT, SCENE_LOAD_WAIT, SCENE_STORY_MAX = 0.3, 6, 10, 20
-- far, near (2026-12-24, the first house, seen by the owner on the test games): the scene itself is loaded everywhere, the place it plays in is
-- not. Started while our player was far off it never got hold of that place's curtain, table and roof, and they stood still here. So our player
-- goes to a far friend first, and the scene waits till they stand there (near; false: not yet, nil: they weren't moved).
local SCENE_FAR, SCENE_FAR_GIVE_UP = 15, 4            -- m; s (they fall, or something else keeps us here: played as it was before)
function coop8_story_scene_near(ago, ground) return ago >= 8 or (ago >= 1 and ground == true) end       -- (187 m took over 4 s, 2026-12-24)
--   only while that friend is in the scene (they walk on: a scene held here for a minute pulled our player after them, into whatever they do
--   now), and never out of a mech or a boat or while down (bound); review 2026-12-24
function coop8_story_scene_far(dist, in_scene, bound) return dist ~= nil and dist > SCENE_FAR and in_scene == true and not bound end
--   s since our story moved last, for coop8_story_scene_action: counted from when we stand there at the earliest, so the step goes first
function coop8_story_scene_hop(p, now, near, story_t)
    if near and not p.near_t then p.near_t = now end
    return now - math.max(p.t, story_t, p.near_t or p.t)
end
--   a friend's scene can be played here now: not in the handcuffs (their chase is each player's own; we would be taken out of ours)
function coop8_story_scene_ready(playing, settled, holds, cuffed) return playing == true and settled == true and not holds and not cuffed end
--   never sent: Rose asleep in her crib, two scenes in turns for good (asked by name they say they could be skipped)
local OWN_SCENES = { c10e050_01 = true, c10e050_02 = true }
function coop8_story_scene_mine(name) return OWN_SCENES[name] == true end
--   the friend's story step starts such a scene here by itself: it waits a moment for word of one, and then for our player to stand there.
--   scene: a scene of theirs that waits here, true: we're there, false: not yet, nil: none
function coop8_story_step_scene_wait(age, far, scene)
    if scene == false then return age < 11 end
    return scene == nil and far == true and age < 1.0
end
function coop8_story_scene_action(age, loaded, steps_waiting, pulled, other_chapter, hop_age, far, near)
    if age < SCENE_MIN_WAIT then return "wait" end
    if loaded and far and not pulled and not other_chapter and age < SCENE_FAR_GIVE_UP then return "pull" end
    if loaded and pulled and near == false then return "wait" end
    if not loaded then
        if other_chapter then return "drop" end      -- never pulled into another chapter: its map wouldn't load
        if not pulled then return "pull" end
        if age > SCENE_LOAD_WAIT then return "drop" end
        return "wait"
    end
    if steps_waiting > 0 and (hop_age or age) < SCENE_STORY_WAIT and age < SCENE_STORY_MAX then return "wait" end
    return "play"
end
-- Our own story first (2026-12-22, Shadows of Rose's prologue started together: the friend's opening scene was played here
-- 1 s after our new game was asked for, our own story then waited for good for the scene it hadn't started itself, and the
-- guest stayed in the prologue). A scene that comes while we load or while a scene of ours runs is held, and then
-- SCENE_OWN_FIRST s more: if our story starts it meanwhile the friend's copy is dropped as played. p.t starts again after the
-- wait (the ages count from there), p.got = when it came. ready: in play, settled, no scene here. Pure but for p.
local SCENE_OWN_FIRST = 1.5
function coop8_story_scene_hold(p, now, ready)
    if not ready then p.held, p.got = now, p.got or p.t return true end
    if p.held then
        if now - p.held < SCENE_OWN_FIRST then return true end
        p.held, p.t = nil, now
    end
    return false
end
-- A friend's scene held here for so long that it is of another part of the story by now isn't played any more (2026-12-24, the
-- cult house: two of its scenes played 11 and 8 minutes late, in the next place, out of order). got: when it came, newer: a
-- later scene of the friend waits behind it (they are past this one). Pure.
local SCENE_LATE, SCENE_LATE_MAX = 60, 180
function coop8_story_scene_stale(got, now, newer)
    return now - got > (newer and SCENE_LATE or SCENE_LATE_MAX)
end
-- The friend's story step comes while a scene of ours runs: how long (s) does it wait for it? A cutscene is skipped after a moment and waited for
-- (SCENE_WAIT_JOIN for a joiner catching up: one that won't skip took 2 minutes each, bots 2026-11-28). One you play in ends by what its player
-- does, and the step it belongs to is what listens: moved on, it can't be ended any more. PLAYED: seen to be so. The truck out of the burning
-- barn (bots 2026-12-24): the friend drove out first, 20 s later ours didn't take the pedal any more and we sat there for good. Pure.
local PLAYED = { c21e400_01 = true }
local SCENE_WAIT, SCENE_WAIT_JOIN = 120, 45
function coop8_story_scene_wait(names, skippable, joiner)
    for _, n in ipairs(names) do if PLAYED[tostring(n):match("^%S+")] then return math.huge end end
    return joiner and SCENE_WAIT_JOIN or SCENE_WAIT
end
-- A scene that can't be skipped and leaves our player free holds nothing here: Rose asleep in her crib (c10e050_01/02, in turns, for good) kept
-- the friend's dinner scene, their story and the way to the village from the guest (bots 2026-12-24, t_crib.py); the Duke talking is another.
-- Only once the same scenes have run FREE_AFTER s with our player out of them: at a scene's start the body isn't in it yet. w: { names, t, seen }.
-- skippable: any of them is a cutscene, ours: it has our player. Pure but for w.
local FREE_AFTER, FREE_GAP = 3, 10
function coop8_story_scene_free(w, now, names, skippable, ours)
    local held, key = skippable == true or ours == true, table.concat(names, " ")
    for _, n in ipairs(names) do if PLAYED[tostring(n):match("^%S+")] then held = true end end
    if held or key ~= w.names or now - (w.seen or -100) > FREE_GAP then w.names, w.t = key, now end
    w.seen = now
    return not held and now - w.t > FREE_AFTER
end
-- Since when does the friend's story wait for this scene? Counted by the scene, not by the step: three steps that came during one long scene
-- waited 2 minutes each (review 2026-12-24). w: { name, t, seen }, forgotten when no step asked for a while. Pure but for w.
function coop8_story_scene_since(w, name, now)
    if w.name ~= name or now - (w.seen or -100) > 10 then w.name, w.t = name, now end
    w.seen = now
    return w.t
end
local scene_waited = {}
-- Is a replayed scene stuck? Not by its length (a scene of 130 s was skipped after 120 s, for BOTH players: the skip is
-- shared), but when it stays on one cut for REPLAY_WATCHDOG s. cut: the scene's name and cut number, nil = can't be read
-- (then from its start). Pure but for w.
function coop8_story_scene_stuck(w, now, cut)
    if cut ~= nil and cut ~= w.cut then w.cut, w.cut_t = cut, now end
    return now - (w.cut_t or w.t) > REPLAY_WATCHDOG
end
-- Is the friend's scene from another chapter than the one we stand in? Scene names carry the chapter as c<A><B>e...
-- (c22e201_00 = Chapter2_2; B = 0 for a chapter without parts: Chapter 1's scenes are c10e...), our chapter is
-- "Chapter<A>" or "Chapter<A>_<B>" (coop8_current_chapter). (Review 2026-11-29: "Chapter1_0" was compared with
-- "Chapter1", so every Chapter 1 scene counted as another chapter's and was dropped.) Unknown either side: false. Pure.
-- Shadows of Rose's: c10<B>e... (c102e210_00 = one of the Chapter10_2_... ones), against "Chapter10_<B>[_<C>]" (2026-12-22).
function coop8_story_scene_other_chapter(scene_name, mine)
    local rose = tostring(scene_name):match("^c10(%d+)e")
    local rm = tostring(mine):match("^Chapter10_(%d+)")
    if rose or rm then
        if not mine then return false end
        return rose ~= rm and rose ~= "0" and tostring(scene_name):match("^c%d+e") ~= nil
    end
    local a, b = tostring(scene_name):match("^c(%d)(%d)e")
    -- (2026-12-27: Chapter3_122, the short one between Chris's and the last, has the last one's numbers: c32e000 and c32e101. A friend still
    -- in it was taken into the last chapter's first scene, its map not loaded, and never came out of it.)
    if a == "3" and b == "2" and (mine == "Chapter3_122" or mine == "Chapter3_2") then
        local e = tostring(scene_name):match("^c32e(%d+)")
        return (e == "000" or e == "101") ~= (mine == "Chapter3_122")
    end
    local ma, mb = tostring(mine):match("^Chapter(%d+)_?(%d*)$")
    if not a or not ma then return false end
    if a ~= ma then return true end
    if b == "0" or mb == "" then return false end
    return b ~= mb
end
coop8_scenes_played_here = coop8_scenes_played_here or {}
local played_here = coop8_scenes_played_here
-- Our world going back (a Restart, a load, a new game: coop8_enemies.lua's jump hooks) forgets them (audit 2026-12-18:
-- after a Restart to before a scene, the friend's playing of it was refused here for the whole run).
coop8_world_jump_listeners = coop8_world_jump_listeners or {}
coop8_world_jump_listeners.story = function(kind)
    if coop8_story_gen ~= GEN then return end
    local n = 0
    if coop8_story_pool_flush then coop8_story_pool_flush() end
    for k in pairs(played_here) do played_here[k] = nil n = n + 1 end
    if n > 0 then log("our world goes back (" .. tostring(kind) .. "): " .. n .. " scenes played here forgotten") end
end
local RESEND_GUARD = 30     -- s: a scene we just played or applied isn't sent / applied again (no echo loops)
local recent = {}           -- scene name -> os.clock() when we last started it (ours or the friend's)
local applying = nil        -- the friend's scene we are starting right now (its own request must not be sent back)
local pending = {}          -- friend's scenes waiting for a moment we can play them
-- m from our player to that friend (nil: one of the two not to be seen), and whether there is ground under ours
local function friend_far(from)
    local f = coop8_friend_pos and coop8_friend_pos(os.clock(), from)
    local pm = sdk.get_managed_singleton("app.PropsManager")
    local go = pm and safe(pm.get_field, pm, "<Player>k__BackingField")
    local v = go and safe(function() return go:call("get_Transform"):call("get_Position") end)
    if not f or not v then return nil end
    return ((v.x - f.px) ^ 2 + (v.y - f.py) ^ 2 + (v.z - f.pz) ^ 2) ^ 0.5
end
local function on_ground()
    local pm = sdk.get_managed_singleton("app.PropsManager")
    local go = pm and safe(pm.get_field, pm, "<Player>k__BackingField")
    local mc = go and safe(go.call, go, "getComponent(System.Type)", sdk.typeof("app.MoveController"))
    return mc ~= nil and safe(mc.get_field, mc, "<IsFoundGround>k__BackingField") == true
end
-- their scene now (see coop8_story_scene_far)
local function far_scene(from, dist)
    local f = coop8_friend_pos and coop8_friend_pos(os.clock(), from)
    local bound = (coop8_mech and (coop8_mech.riding or coop8_mech.boat)) or (coop8_revive and coop8_revive.downed)
    return coop8_story_scene_far(dist, f ~= nil and coop8_ghost_hide_for_scene ~= nil and coop8_ghost_hide_for_scene(f.flags, false), bound)
end
-- that friend's scene that waits here: is our player there for it (see coop8_story_step_scene_wait)
local function scene_there(from, now)
    for _, q in ipairs(pending) do
        if q.from == from then
            if q.pulled_t then return coop8_story_scene_near(now - q.pulled_t, on_ground()) end
            return not far_scene(from, friend_far(from))
        end
    end
    return nil
end

local function is_story_scene(name) return type(name) == "string" and name:match("^c%d+e%d+") ~= nil end
local function event_managers()
    local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    local arr = safe(function() return scene:call("findComponents(System.Type)", sdk.typeof("app.GameEventManager")) end)
    return arr and safe(coop8_elements, arr) or {}
end
local function event_manager() return event_managers()[1] end
-- Is a scene running here? Every level folder has its own app.GameEventManager (113 in the village chapter), so all
-- of them are asked (the first one alone said "no" during the church-yard scene, 2026-11-27). Asked at most 5 times
-- a second; the other scripts use it too.
-- Enemy pools have event managers too (an enemy's own scripted action, e.g. a lycan's grab): those are not scenes.
-- A lycan-pool event stuck "running" in the bot's game (folder .../c02_1_CharacterPool/c02_1_AsyncCharacterPool/
-- em1240Pool, 2026-11-27 12:22) held the bot's following, its story follower and the friend's body as if a cutscene
-- played. Managers under a "CharacterPool" folder are left out (looked up once per manager, by address).
-- (audit 2026-12-18) A chapter load frees managers and their addresses come back as others: the list starts again
-- every POOL_FOR s and at our world's jumps (coop8_world_jump_listeners.story, below).
local pool_mgr, pool_mgr_t, POOL_FOR = {}, os.clock(), 30
function coop8_story_pool_cache()      -- (dev test t_pool_cache)
    return { list = pool_mgr, set_t = function(t) pool_mgr_t = t end }
end
local function pool_flush() pool_mgr, pool_mgr_t = {}, os.clock() end
coop8_story_pool_flush = pool_flush
local function is_pool_manager(g)
    local a = safe(g.get_address, g)
    if a == nil then return false end
    local v = pool_mgr[a]
    if v == nil then
        local go = safe(g.call, g, "get_GameObject")
        local f = go and safe(go.call, go, "get_Folder")
        local path = f and safe(f.call, f, "get_Path") or ""
        v = path:find("CharacterPool", 1, true) ~= nil
        pool_mgr[a] = v
    end
    return v
end
-- A scene that is only QUEUED (in _RunningEventHandleList with _IsStarted false) for more than STALE_QUEUED s is
-- not a running scene (2026-11-28 drop-in test: c21e600_00 sat queued and never started in the joiner's game, even
-- with its player next to the host; "a scene is running" then held the catch-up, the friend's body and "Go to my
-- friend" for good). A real scene starts within a second or two of being queued.
local STALE_QUEUED = 10
local queued_seen = {}      -- handle address -> os.clock() first seen not started
local function manager_playing(g, now)
    local list = safe(g.get_field, g, "_RunningEventHandleList")
    local n = list and safe(list.call, list, "get_Count") or 0
    if n == 0 then return true end                       -- can't tell: running
    for i = 0, n - 1 do
        local h = safe(list.call, list, "get_Item", i)
        if not h then return true end
        if safe(h.get_field, h, "_IsStarted") ~= false then return true end   -- started (or unknown)
        local a = safe(h.get_address, h)
        if not a then return true end
        queued_seen[a] = queued_seen[a] or now
        if now - queued_seen[a] < STALE_QUEUED then return true end
    end
    return false                                         -- only stale queued scenes
end
local ev_run, ev_run_t = false, -100
local stale_logged = {}
function coop8_event_running(now)
    now = now or os.clock()
    if now - ev_run_t < 0.2 then return ev_run end
    ev_run_t = now
    ev_run = false
    if os.clock() - pool_mgr_t > POOL_FOR then pool_flush() end
    for _, g in ipairs(event_managers()) do
        if safe(g.call, g, "isRunningEvent(System.Boolean)", false) == true and not is_pool_manager(g) then
            if manager_playing(g, now) then ev_run = true break end
            local a = safe(g.get_address, g)
            if a and not stale_logged[a] then
                stale_logged[a] = true
                log("a scene has been queued for " .. STALE_QUEUED .. " s without starting: not counted as running")
            end
        end
    end
    return ev_run
end
-- The scenes running now, by name, for the log (2026-11-28: a joiner catching up sat in scenes that took ~22 skips
-- "ok" each and never ended; which ones?). Each manager's _RunningEventHandleList entries (seen 2026-11-28 at the
-- truck moment: c21e360_00 queued but not started, c21e400_01 started). The entry's name is read whichever way works.
local function handle_name(h)
    for _, getter in ipairs({ "get_EventName", "get_Name", "get_eventName" }) do
        local v = safe(h.call, h, getter)
        if type(v) == "string" and v ~= "" then return v end
    end
    for _, f in ipairs({ "_EventName", "EventName", "_Name", "Name" }) do
        local v = safe(h.get_field, h, f)
        if type(v) == "string" and v ~= "" then return v end
    end
    local s = safe(h.call, h, "ToString")
    return type(s) == "string" and s or "?"
end
function coop8_running_scene_names()
    local out = {}
    for _, g in ipairs(event_managers()) do
        if safe(g.call, g, "isRunningEvent(System.Boolean)", false) == true and not is_pool_manager(g) then
            local list = safe(g.get_field, g, "_RunningEventHandleList")
            local n = list and safe(list.call, list, "get_Count") or 0
            for i = 0, n - 1 do
                local h = safe(list.call, list, "get_Item", i)
                if h then
                    local started = safe(h.get_field, h, "_IsStarted")
                    out[#out + 1] = handle_name(h) .. (started == false and " (not started)" or "")
                end
            end
            if n == 0 then
                local go = safe(g.call, g, "get_GameObject")
                out[#out + 1] = "manager " .. tostring(go and safe(go.call, go, "get_Name"))
            end
        end
    end
    return out
end
-- Is the scene `name` started here: a handle of that name, _IsStarted true, in a manager that isn't an enemy pool's?
-- (review 2026-11-30: "an event is running" at 0.4 s could be another scene, or nothing yet while ours was queued)
local function scene_started(name)
    for _, g in ipairs(event_managers()) do
        if not is_pool_manager(g) then
            local list = safe(g.get_field, g, "_RunningEventHandleList")
            local n = list and safe(list.call, list, "get_Count") or 0
            for i = 0, n - 1 do
                local h = safe(list.call, list, "get_Item", i)
                if h and safe(h.get_field, h, "_IsStarted") == true then
                    local hn = handle_name(h)
                    if hn == name or hn:find(name, 1, true) then return true end
                end
            end
        end
    end
    return false
end
coop8_story_scene_started = scene_started       -- (for the tests)
local function scene_loaded(name)
    local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    local arr = safe(function() return scene:call("findComponents(System.Type)", sdk.typeof("app.GameEventSetting")) end)
    for _, c in ipairs(arr and (safe(coop8_elements, arr) or {}) or {}) do
        local go = safe(c.call, c, "get_GameObject")
        if go and safe(go.call, go, "get_Name") == name then return true end
    end
    return false
end

-- Ours: a scene the game starts here goes to the friend - a cutscene only (2026-11-30, owner: "for things like the
-- books that interactable I don't think the player should be pulled to those"). A scene that can't be skipped is one
-- you play in or look at something in (a book, Rose's crib, carrying her: c10e050 went back and forth between the
-- games five times) and stays this game's own. Whether it can be skipped is known once it runs, so it is sent
-- SHARE_AFTER s after it was asked for (the friend's game waits SCENE_MIN_WAIT for it anyway). Pure:
local SHARE_AFTER, SHARE_GIVE_UP = 0.4, 5
function coop8_story_share_decision(age, running, skippable)
    if age < SHARE_AFTER then return "wait" end
    if running then return skippable and "send" or "keep" end
    if age > SHARE_GIVE_UP then return "drop" end          -- (it never ran here)
    return "wait"
end
local to_share = {}           -- scene name -> when this game asked for it
local m = sdk.find_type_definition("app.GameEventManager"):get_method("requestPlayEventImpl")
sdk.hook(m, function(args)
    if coop8_story_gen ~= GEN then return end
    local name = safe(function() return sdk.to_managed_object(args[3]):call("ToString") end)
    if not is_story_scene(name) then return end
    played_here[name] = os.clock()
    local now = os.clock()
    if applying == name then recent[name] = now return end
    if recent[name] and now - recent[name] < RESEND_GUARD then return end
    recent[name] = now
    to_share[name] = now                  -- sent once it runs, if it can be skipped (the frame callback below)
end, function(r) return r end)

-- Chapter changes (2026-11-27): the in-game change is app.ChapterFolderController.requestChangeChapter_InGame(
-- String from, String to); a bot went Chapter1 -> Chapter2_1 with it in ~3 s. (SceneTransitionManager's one-argument
-- requestChangeChapter_InGame only unloads the chapter and left a bot with nothing loaded: never call that one.)
local applying_chapter = nil
-- Chapters this game left, and when (2026-11-27 17:17): right after following the friend from Chapter2_5 to 2_7,
-- a late c02_5_ story step from the friend (its 2_5 flows were still loaded beside 2_7's) made the flow follower
-- below "follow" back to 2_5; the next jump started from the wrong chapter and the bot's game was left with no
-- story loaded. A chapter left in the last LEFT_FOR s is never followed back into by a story step.
coop8_left_chapters = coop8_left_chapters or {}
-- The chapter this game last went into (any way: its own story, the switcher, following the friend). Never asked
-- for again (2026-11-27 18:02): at c02_7_Main 400 Chapter2_7 swaps its story out for a moment (c02_7_Main gone,
-- the village's c02_1_ flows loaded as scenery); the friend's c02_7_ steps then looked like a chapter this game
-- wasn't in, it asked Chapter2_1 -> Chapter2_7 while standing in 2_7, and crashed (c0000005) 5 ms later.
coop8_entered_chapter = coop8_entered_chapter or nil
local LEFT_FOR = 600
-- Settling (2026-11-27 17:26): a freshly started bot game followed the friend Chapter1 -> 2_5 while it was still
-- on the "Continue" screen, again a minute later, and 2_5 -> 2_7 25 s after that; it crashed (c0000005) 5 s later.
-- A chapter is asked for only when this game is really in play (a player, no load running), at least
-- CHAPTER_GAP s after the last chapter change asked here, and once the chapter asked for last has its story
-- loaded (or CHAPTER_WAIT s have passed).
local CHAPTER_GAP, CHAPTER_WAIT = 45, 150
coop8_last_chapter_ask = coop8_last_chapter_ask or nil     -- { to = name, t = os.clock() }
-- In play = a placed player, no save load, no scene transition running (the "F to continue" screen after a load
-- is a transition at MainLoopNo 12 with GUISceneLoading drawn: a player exists there already, so that alone let
-- a bot follow before it was in the game, 2026-11-27 17:31).
-- (the loading checks come first: the last world's player, asked for its place while a load took it away, is a call on a
-- destroyed object; review 2026-12-21)
local function in_play()
    local H = sdk.find_type_definition("app.SaveLoadHelper")
    local m = H and H:get_method("IsNowLoad")
    if m and safe(m.call, m, nil) == true then return false end
    local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
    if stm and safe(stm.call, stm, "get_isRunningTransition") == true then return false end
    local pm = sdk.get_managed_singleton("app.PropsManager")
    local go = pm and safe(pm.get_field, pm, "<Player>k__BackingField")
    if not go then return false end
    if coop8_menu_player and coop8_menu_player(go) then return false end     -- the main menu's own Ethan (2026-11-29)
    local v = safe(function() return go:call("get_Transform"):call("get_Position") end)
    if not v or math.abs(v.x) + math.abs(v.y) + math.abs(v.z) < 0.01 then return false end
    local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    local arr = safe(function() return scene:call("findComponents(System.Type)", sdk.typeof("app.GUISceneLoading")) end)
    for _, c in ipairs(arr and safe(coop8_elements, arr) or {}) do
        local g = safe(c.call, c, "get_GameObject")
        if g and safe(g.call, g, "get_DrawSelf") == true then return false end
    end
    return true
end
-- For the other scripts (coop8_items.lua: key items change only while in play; coop8_join.lua asks every frame).
-- in_play scans the scene for loading screens (~0.2 ms), so their answer is at most 0.2 s old (2026-11-28, profile).
local play_t, play_v = -1, false
coop8_in_play = function()
    local now = os.clock()
    if now - play_t >= 0.2 then play_t, play_v = now, in_play() end
    return play_v
end
-- Settled (2026-11-28): in play without a break for SETTLE_IN_PLAY s, and no chapter change asked here in the last
-- SETTLE_AFTER_CHAPTER s. Things from the friend that change this game's world (enemies brought out or finished,
-- key items) wait for it. Bot B crashed (c0000005) 2.5 s after bringing out 10 of the friend's enemies in one frame,
-- 3 s into a chapter change, while the new chapter was still loading (drop-in test 2026-11-28 19:56).
local SETTLE_IN_PLAY, SETTLE_AFTER_CHAPTER = 6, 10
local settle_since, settle_t = nil, -100
-- since when we are in play without a break; a gap nobody looked in (over SETTLE_GAP s: a load can have come and gone,
-- and once did: "settled" was true with the load still on, review 2026-12-21) starts it again. Pure.
local SETTLE_GAP = 2.0
function coop8_settle_since(since, last, now, playing)
    if not playing then return nil end
    if since == nil or now - last > SETTLE_GAP or now < last then return now end
    return since
end
function coop8_settled(now)
    now = now or os.clock()
    if now - settle_t > 0.5 then
        settle_since = coop8_settle_since(settle_since, settle_t, now, in_play())
        settle_t = now
    end
    local last = coop8_last_chapter_ask
    if last and now - last.t < SETTLE_AFTER_CHAPTER then return false end
    return settle_since ~= nil and now - settle_since >= SETTLE_IN_PLAY
end
-- s in play without a break (0: not in play): for what mustn't wait for "settled", only for the load to be over
function coop8_play_for(now)
    coop8_settled(now)
    return settle_since and now - settle_since or 0
end
local function chapter_settled(now)
    local last = coop8_last_chapter_ask
    if not last then return true end
    if now - last.t < CHAPTER_GAP then return false end
    if now - last.t > CHAPTER_WAIT then return true end
    for name in pairs(coop8_story_flows and coop8_story_flows() or {}) do
        if coop8_flow_chapter(name) == last.to then return true end
    end
    return false
end
local function left_recently(ch) local t = ch and coop8_left_chapters[ch] return t ~= nil and os.clock() - t < LEFT_FOR end
local cfc_m = sdk.find_type_definition("app.ChapterFolderController"):get_method("requestChangeChapter_InGame")
sdk.hook(cfc_m, function(args)
    if coop8_story_gen ~= GEN then return end
    local from = safe(function() return sdk.to_managed_object(args[3]):call("ToString") end)
    local to = safe(function() return sdk.to_managed_object(args[4]):call("ToString") end)
    if not from or not to then return end
    if from ~= to then coop8_left_chapters[from] = os.clock() coop8_left_chapters[to] = nil coop8_entered_chapter = to end
    if applying_chapter == to then return end
    if coop8_send_event then coop8_send_event("chapter " .. from .. " " .. to) end
end, function(r) return r end)
local pending_chapter = nil
-- Our own story's last step (a flow node our game reached and sent), and the rule for following the friend into a
-- chapter (2026-11-29). requestChangeChapter_InGame loads the new chapter's story but not its map: at the end of
-- 2-1 the owner's game reached c02_1_Main 1800 itself (11:57:14) and its own move into Chapter2_2 was about to
-- start when the friend's arrived first and the scripted change ran (11:57:17): no terrain, broken. A game that
-- moved its own story in the last OWN_EDGE s is playing that chapter's end itself: it waits up to OWN_WAIT s for
-- its own chapter change before following. A game really behind follows as before. Pure, for the tests.
local own_step_t = nil
local OWN_EDGE, OWN_WAIT = 30, 60
local CHAPTER_JUMPS = false          -- scripted chapter changes (they leave the map unloaded: see the pending block)
local told_chapters = {}
function coop8_story_follow_decision(own_age, pending_age)
    if own_age ~= nil and own_age < OWN_EDGE and pending_age < OWN_WAIT then return "wait" end
    return "follow"
end
-- Chapter order: "Chapter<major>[_<minor>]" -> a number (Chapter1 = 100, Chapter2_1 = 201, Chapter2_2 = 202...).
-- Unknown names rank 0.
-- Following the friend into a chapter: forward only (2026-11-29, bot A: a game in Chapter2_2 followed its friend
-- back to Chapter2_1 0.5 s after loading and crashed, c0000005; the old check compared only the main number). The
-- only backward moves are the hub Chapter2_6 into its side chapters 2_3 / 2_4 / 2_5, entered from it in play. Pure.
local HUB_SIDES = { Chapter2_6 = { Chapter2_3 = true, Chapter2_4 = true, Chapter2_5 = true } }
function coop8_story_chapter_follow_allowed(cur, to)
    if coop8_other_story(cur, to) then return false end
    if coop8_chapter_rank(to) > coop8_chapter_rank(cur) then return true end
    return HUB_SIDES[tostring(cur)] ~= nil and HUB_SIDES[tostring(cur)][tostring(to)] == true
end
local function find_all_story(tn)
    local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    local arr = safe(function() return scene:call("findComponents(System.Type)", sdk.typeof(tn)) end)
    return arr and safe(coop8_elements, arr) or nil
end

-- Skipping a scene (2026-11-27). The pause menu's "Skip" is app.EventSystemApp.requestEventSkip() (singleton); a
-- scene that can't be skipped answers isNoSkipEvent() = true. When one player skips, the friend's game skips too
-- ("skip"): otherwise the skipper's story runs ahead while the friend still watches, and moving a story flow on in
-- the middle of a cutscene froze the game (c21e600_00, four times).
local skip_applying, skip_wanted_t = false, nil
local function event_system() return sdk.get_managed_singleton("app.EventSystemApp") end
local function can_skip()
    local es = event_system()
    return es ~= nil and safe(es.call, es, "isNoSkipEvent()") ~= true
end
-- Can THIS scene be skipped? EventSystemApp.isNoSkipEvent(name) answers per scene (bot A, barn, 2026-11-30: with
-- c21e160_01 and c21e156_00 both running, isNoSkipEvent() said true, by name c21e156_00 true and c21e160_01 false).
-- Unanswered: the current event's answer.
local function can_skip_scene(name)
    local es = event_system()
    local v = es and safe(es.call, es, "isNoSkipEvent(System.String)", name)
    if v == nil then return can_skip() end
    return v ~= true
end
-- One skip at a time (2026-11-27 20:20): a skip asked twice within a second (the friend's skip passed on, and another
-- one asked here) hit a scene that was just ending: the skip's fade-out ("EventSystemApp.requestEventSkip") never
-- came back in, and the pause menu stayed open and locked (input forbidden "for fade"); only a restart cleared it.
-- A skip is asked only while a cutscene is really running here, and never twice within SKIP_GAP s.
local SKIP_GAP = 5.0
local skip_last_t = -100
local skip_last_names, skip_names_t = nil, nil
local function skip_here(why)
    local es = event_system()
    if not es or safe(es.call, es, "get_isRequestedEventSkip") == true or safe(es.call, es, "isSkipEvent") == true then return false end
    local now = os.clock()
    if now - skip_last_t < SKIP_GAP then return false end
    if not (coop8_event_running and coop8_event_running(now)) or not can_skip() then return false end
    skip_last_t = now
    skip_applying = true
    local ok = pcall(es.call, es, "requestEventSkip")
    skip_applying = false
    -- which scene, and what the skip system says, at most once per 30 s per set of scenes
    local names = table.concat(coop8_running_scene_names and (safe(coop8_running_scene_names) or {}) or {}, ", ")
    local detail = ""
    if names ~= skip_last_names or now - (skip_names_t or -100) > 30 then
        skip_last_names, skip_names_t = names, now
        detail = string.format(" scenes [%s] requested=%s skipping=%s", names,
            tostring(safe(es.call, es, "get_isRequestedEventSkip")), tostring(safe(es.call, es, "isSkipEvent")))
    end
    if coop8_vote_skipped then coop8_vote_skipped() end
    log("scene skipped here (" .. why .. "), ok=" .. tostring(ok) .. detail)
    return ok
end
-- A cutscene (a scene that can be skipped), as opposed to a scene you play in (carrying the baby).
function coop8_cutscene_running(now) return coop8_event_running(now) and can_skip() end
-- Does a scene here hide the friend's body? Any that can be skipped, and one that can't (the truck, the machine that cuts the cuffs) once it has
-- our own player: before 2026-12-24 the friend stood in those. One that leaves our player free (the Duke talking) doesn't: they'd just vanish.
--   coop8_story_scene_hides(running, skippable, has_us)      pure
function coop8_story_scene_hides(running, skippable, has_us) return running == true and (skippable == true or has_us == true) end
function coop8_scene_ours(now)
    if coop8_event_running(now) ~= true then return false end
    local skippable = can_skip()
    if skippable then return coop8_story_scene_hides(true, true, false) end
    local pm = sdk.get_managed_singleton("app.PropsManager")
    local me = pm and safe(pm.get_field, pm, "<Player>k__BackingField")
    local mo = me and safe(me.call, me, "getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
    local l = mo and safe(mo.call, mo, "getLayer", 0)
    return coop8_story_scene_hides(true, skippable, l ~= nil and safe(l.call, l, "get_Jacked") == true)
end
-- Does what runs here hold the friend's story back (their steps, their scenes, the way to their chapter)?
local free_w = {}
local holds_t, holds = -100, false           -- (reading the scenes' names searches the scene: 5 times a second)
function coop8_scene_holds(now)
    if coop8_event_running(now) ~= true then free_w.names, holds_t = nil, -100 return false end
    if now - holds_t < 0.2 and now >= holds_t then return holds end
    -- (can_skip, not can_skip_scene: by name the crib's loop answers that it could be skipped, only the game's own answer says it can't)
    holds_t, holds = now, not coop8_story_scene_free(free_w, now, coop8_running_scene_names() or {}, can_skip(), coop8_scene_ours(now))
    return holds
end
-- our scenes to the friend once we know they are cutscenes (to_share, above): judged once that very scene has
-- started here (scene_started), 5 times a second
local share_look_t = -100
re.on_frame(function()
    if coop8_story_gen ~= GEN or next(to_share) == nil then return end
    local now = os.clock()
    if now - share_look_t < 0.2 and now >= share_look_t then return end
    share_look_t = now
    for name, t in pairs(to_share) do
        local running = now - t >= SHARE_AFTER and scene_started(name)
        local d = coop8_story_share_decision(now - t, running, running and not coop8_story_scene_mine(name) and can_skip_scene(name))
        if d == "send" then
            to_share[name] = nil
            if coop8_send_event then coop8_send_event("scene " .. name) end
        elseif d == "keep" then
            to_share[name] = nil
            log(name .. ": not shared (it can't be skipped: a scene you play in or look at)")
        elseif d == "drop" then
            to_share[name] = nil
        end
    end
end)
coop8_skip_scene = function(why)          -- for the bots (a player's own skip goes through the hook below)
    if not (coop8_event_running(os.clock()) and can_skip()) then return false end
    local ok = skip_here(why or "asked")
    if ok and coop8_send_event then coop8_send_event("skip") end
    return ok
end
do
    local td = sdk.find_type_definition("app.EventSystemApp")
    local m = td and td:get_method("requestEventSkip")
    if m then sdk.hook(m, function(args)
        if coop8_story_gen ~= GEN or skip_applying then return end
        -- (the host's setting: a skip may only be a vote, coop8_vote.lua)
        if coop8_vote_press and coop8_vote_press(os.clock()) then return sdk.PreHookResult.SKIP_ORIGINAL end
        if coop8_send_event then coop8_send_event("skip") end
    end, function(r) return r end) end
end

-- Story flow (2026-11-27). The story is app.LevelFlowManager: one named flow per area or side story ("c01_Main",
-- "c02_1_Main", "c02_1_BarnMain", ... 73 in the game), each a straight chain of numbered nodes ("300" -> "400" -> ...)
-- in its app.LevelFlowController's behaviour tree (field FSM). The game moves a flow on with
-- LevelFlowManager.sendNextNode(flow) and, on loading a save, puts it on a node with
-- LevelFlowController.changeProgressiveNumber(node, true). The node then sets the flow's number
-- (requestChangeProgressiveNumber), which switches the numbered level folders (c02_1_Main_550) on and off.
-- Shared as "flow <name> <node>": the friend's game is moved the same way the game moves itself. (Setting the raw
-- number instead leaves the tree behind: a bot walk that did so stalled one game and froze the other.)
local flow_known, flow_t = nil, 0
local flow_applying = {}     -- flow -> node we moved to on the friend's word (not sent back)
local flow_pending = {}      -- list of { name, node, t } from the friend, applied in order
local story_hop_t = -100     -- when our story last moved on the friend's steps (a waiting scene counts from it)
local flow_off, flow_off_t = false, -100
local function find_all(tn)
    local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    local arr = safe(function() return scene:call("findComponents(System.Type)", sdk.typeof(tn)) end)
    return arr and safe(coop8_elements, arr) or nil
end
local function read_flows()
    local list = find_all("app.LevelFlowController")
    if not list then return nil end
    local t = {}
    for _, c in ipairs(list) do
        local go = safe(c.call, c, "get_GameObject")
        local name = go and safe(go.call, go, "get_Name")
        local bt = safe(c.get_field, c, "FSM")
        local node = bt and (safe(bt.call, bt, "getTreeCount") or 0) > 0 and safe(bt.call, bt, "getCurrentNodeName", 0)
        if name and node and node ~= "" then t[name] = { node = tostring(node), c = c, bt = bt } end
    end
    return t
end
function coop8_story_pending_count() return #flow_pending end      -- (for the tests)
coop8_story_flows = function()
    local t, out = read_flows() or {}, {}
    for k, v in pairs(t) do out[k] = v.node end
    return out
end
local function has_node(bt, node)
    return safe(function()
        for _, n in ipairs(bt:get_tree(0):get_tree_object():get_nodes()) do
            if n:get_full_name() == node then return true end
        end
        return false
    end)
end
local function next_of(bt, node)
    return safe(function()
        for _, n in ipairs(bt:get_tree(0):get_tree_object():get_nodes()) do
            if n:get_full_name() == node then local st = n:get_states() return st[1] and st[1]:get_full_name() end
        end
    end)
end
-- What to do with the friend's step `theirs` while our flow is on `ours` (2026-11-30): "push" (the friend is ahead:
-- go on one node at a time), "drop" (we're past it: our story never goes back) or "jump" (theirs is further on but not
-- found along our flow: put the flow there, the load's way). ahead / behind: theirs found going on from ours / ours
-- going on from theirs. Playtest 2026-11-30 20:10:41: the friend's "c02_1_Main 550" was still waiting when the
-- owner's game reached 700 by itself; it was taken for "not ahead" and the owner's story was put back on 550, and the
-- cellar scene's two lycans came out 10 ms later, outside their scene (the scene had none). Node names are numbers
-- that grow along a flow, which also tells "behind" where the flow can't be read.
-- (audit 2026-12-18) `exists`: theirs is a node of our flow's tree (false: it isn't - a corrupt line, another game
-- version - and the flow is never put on it; nil: the tree couldn't be read, as before).
function coop8_story_step_action(ahead, behind, ours, theirs, exists)
    if ahead then return "push" end
    if behind then return "drop" end
    local o, t = tonumber(ours), tonumber(theirs)
    if o and t and t > o and exists ~= false then return "jump" end
    return "drop"               -- not provably forward: our story stays (review 2026-11-30)
end
-- Which waiting step goes next (playtest 2026-12-05, the farmhouse): the index in the list. Some story nodes move
-- another flow (an AdvanceProgressiveNumberTarget: c02_1_Main 600 and 900, c02_1_BarnMain 270 and 280 in Chapter2_1,
-- all in "...Main" flows). The friend walked into c02_1_Main 800's trigger: Main went 800 -> 1000 through 900, whose
-- target moved c02_1_CultHouse 0 -> 50, and the two steps came over together, the farmhouse's first. The owner's game
-- moved CultHouse 0 -> 50 on the friend's word, then Main 800 -> 900 - and node 900 moved CultHouse again, 50 -> 100,
-- 0.8 s later: node 50, where the villagers come out, was cut short; Elena never came out there and the next cutscene
-- waited for her. So a waiting "...Main" step that came within STEP_BATCH s of the first waiting step (of another flow)
-- goes first; the other is then usually already where the friend is.
local STEP_BATCH = 2.0
-- (playtest 2026-12-19) Not while our player holds a story prop (the cuffs of the chase, c02_1_Main 1400): moved on the
-- friend's word, the chase's own end was cut short and the cuffs never came off. The friend's step waits (and is
-- usually reached by our own game meanwhile).
function coop8_story_push_ok(holding_prop) return holding_prop ~= true end
-- A step that carries the player somewhere is not left before it has (2026-12-22, bots: the lift at the end of Rose's 2-1. The friend was
-- up in the mansion already, so when our player rode up too, the step that takes them there, c10_2_2_Main 50, was pushed on to 100 half
-- a second in: our player stayed in the lift, whose area went away). Such a step's tree has an app.MovePositionActionParam and lies
-- in the step's own folder ("<flow>_<node>"); it runs about 2.5 s and ends in "End". age: s since our story came to the step.
local WARP_START, WARP_MOST = 1.5, 12
function coop8_story_warp_wait(age, trees)
    if age > WARP_MOST then return false end
    for _, t in ipairs(trees) do
        if t.node ~= "End" and (t.on or age < WARP_START) then return true end
    end
    return false
end
local function warp_trees(flow, node)
    local out = {}
    for _, c in ipairs(find_all_story("app.MovePositionActionParam") or {}) do
        pcall(function()
            local go = c:call("get_GameObject")
            local folder = go:call("get_Folder")
            if not folder or folder:call("get_Name") ~= flow .. "_" .. node then return end
            local bt = go:call("getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))
            local n = bt and bt:call("getTreeCount") > 0 and bt:call("getCurrentNodeName", 0)
            out[#out + 1] = { node = n and tostring(n) or "", on = go:call("get_UpdateSelf") == true }
        end)
    end
    return out
end
-- A step that gives our player's control back isn't left before it has either (bots 2026-12-30, Rose's House Beneviento: c10_2_2_Main 350
-- takes it, 370 gives it back half a second in. The friend was at 400 already, so ours was pushed on out of 370 at once, and our player
-- never moved again). Such a step has an app.PlayerFsmSystemSetParameter in its folder, PlayerMoveStop false; the folder comes with the step.
-- And a step that works on our player (app.PlayerFsmActionParameter) runs to its end, control back or not (the same day: 230 gives it back
-- 2 s in and switches the third doll puzzle on after that; ours was pushed out in between, and the puzzle stayed off here for good).
--   taken: the story has our player's control, had: it had at some time in this step, age: s since our story came to the step, trees: its
--   { back, player, node, on }   Pure.
local LOCK_START, LOCK_MOST = 1.5, 12
local function giving(trees)
    for _, t in ipairs(trees) do if t.back and t.on and t.node ~= "End" then return true end end
    return false
end
local function working(trees)
    for _, t in ipairs(trees) do if t.player and t.on and t.node ~= "End" and t.node ~= "" then return true end end
    return false
end
function coop8_story_lock_wait(taken, age, trees, had)
    if not (taken or had) or age > LOCK_MOST then return false end
    return taken and (age < LOCK_START or giving(trees)) or working(trees)
end
-- And if it was left all the same (pushed: we sent the story on while it had our control), it is given back here: 5 s after the first push out of it,
-- with no scene about and nothing in this step that gives it back. Pure.
function coop8_story_lock_free(taken, pushed, scene, since, trees)
    return taken and pushed and not scene and since > 5 and not giving(trees) and (since > LOCK_MOST or not working(trees))
end
function coop8_story_lock_note(l, name, node, now)
    if l.pushed ~= name or l.node ~= node then l.pushed, l.node, l.t = name, node, now end
end
local lock = {}          -- our player's order (go, order), and the pushes while the story had their control (pushed, t)
local function player_taken()
    local pm = sdk.get_managed_singleton("app.PropsManager")
    local go = pm and pm:call("get_Player")
    if not go then lock = {} return false end
    if lock.go ~= go:get_address() then
        lock = { go = go:get_address() }
        for _, c in ipairs(coop8_elements(go:call("get_Components")) or {}) do
            if c:get_type_definition():get_full_name():find("%.PlayerConfigure") then lock.order = c:call("get_order") break end
        end
    end
    local v = lock.order and coop8_elements(lock.order:get_field("IsPlayerNoneOperatable"))[1]
    if type(v) == "userdata" then v = v:get_field("mValue") end
    return v == true
end
local function lock_trees(flow, node)
    local out = {}
    for _, kind in ipairs({ "app.PlayerFsmSystemSetParameter", "app.PlayerFsmActionParameter" }) do
        for _, c in ipairs(find_all_story(kind) or {}) do
            pcall(function()
                local go = c:call("get_GameObject")
                local folder = go:call("get_Folder")
                if not folder or folder:call("get_Name") ~= flow .. "_" .. node then return end
                local back, player = false, kind == "app.PlayerFsmActionParameter"
                local l = not player and (c:get_field("param") or c:get_field("Param"))
                for i = 0, (l and l:call("get_Count") or 0) - 1 do back = back or l:call("get_Item", i):get_field("PlayerMoveStop") == false end
                local bt = go:call("getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))
                local n = bt and bt:call("getTreeCount") > 0 and bt:call("getCurrentNodeName", 0)
                out[#out + 1] = { back = back, player = player, node = n and tostring(n) or "", on = go:call("get_UpdateSelf") == true }
            end)
        end
    end
    return out
end
-- Our step on this flow has our player yet: the friend's waits (true), for a step sent on and for one jumped to (review 2026-12-30: a jump
-- went out of it at once). And if it is left with their control taken, lock_look gives it back.
local function step_holds_us(p, f, now)
    if p.at_node ~= f.node then p.at_node, p.at_t, p.had = f.node, now, nil end
    if coop8_story_warp_wait(now - p.at_t, warp_trees(p.name, f.node)) then
        if p.warp_said ~= f.node then p.warp_said = f.node log("flow " .. p.name .. " " .. f.node .. " is carrying our player: the friend's " .. p.node .. " waits") end
        return true
    end
    local ok, taken = pcall(player_taken)
    taken = ok and taken
    p.had = p.had or taken
    if coop8_story_lock_wait(taken, now - p.at_t, p.had and lock_trees(p.name, f.node) or {}, p.had) then
        if p.lock_said ~= f.node then p.lock_said = f.node log("flow " .. p.name .. " " .. f.node .. " has our player's control or works on them: the friend's " .. p.node .. " waits") end
        return true
    end
    if taken then coop8_story_lock_note(lock, p.name, f.node, now) end
    return false
end
local function lock_look(cur, now)
    if not lock.pushed then return end
    local ok, taken = pcall(player_taken)
    if not ok or not taken or not lock.pushed then lock.pushed = nil return end     -- (another player object by now: a new order, nothing taken from it)
    local f = cur[lock.pushed]
    if f and lock.node ~= f.node then lock.node, lock.t = f.node, now end           -- (a step it came to by itself may be the one)
    if coop8_story_lock_free(taken, true, coop8_scene_holds(now) or not coop8_settled(now), now - lock.t, f and lock_trees(lock.pushed, f.node) or {}) then
        lock.pushed = nil
        log("our player's control, taken by a step the story was pushed on from, given back: " .. tostring(pcall(lock.order.call, lock.order, "switchPlayerFullOperatable", true, 0)))
    end
end
function coop8_story_pick_pending(list)
    local h = list[1]
    if not h or h.name:find("Main$") then return 1 end
    for i = 2, #list do
        local q = list[i]
        if q.name ~= h.name and q.name:find("Main$") and math.abs((q.t0 or q.t) - (h.t0 or h.t)) <= STEP_BATCH then return i end
    end
    return 1
end
local function poll_flow(now)
    if now - flow_t < 0.25 then return end
    flow_t = now
    if now - flow_off_t > 2 then flow_off_t = now local t = fs.read("coop8_noprog.txt") flow_off = t ~= nil and t ~= "" end   -- dev switch
    if flow_off then flow_known = nil flow_pending = {} return end
    local cur = read_flows()
    if not cur then return end
    if flow_known then
        for name, f in pairs(cur) do
            local was = flow_known[name]
            if was ~= nil and was ~= f.node then
                local following = false
                for _, q in ipairs(flow_pending) do if q.name == name then following = true end end
                if flow_applying[name] == f.node then flow_applying[name] = nil
                elseif following then      -- a node passed on the way to where the friend is
                elseif coop8_send_event then coop8_send_event("flow " .. name .. " " .. f.node) own_step_t = os.clock() log("flow " .. name .. " " .. was .. " -> " .. f.node .. " (sent)") end
            end
        end
    end
    flow_known = {}
    for name, f in pairs(cur) do flow_known[name] = f.node end
    local okk, errk = pcall(lock_look, cur, now)
    if not okk and now - (lock.err_t or -100) > 10 then lock.err_t = now log("control look error: " .. tostring(errk)) end
    local first = coop8_story_pick_pending(flow_pending)
    if first > 1 then
        local q = table.remove(flow_pending, first)
        table.insert(flow_pending, 1, q)
        log("flow " .. q.name .. " " .. q.node .. " first (it came with " .. flow_pending[2].name .. " " .. flow_pending[2].node .. ", which its nodes may move)")
    end
    local p = flow_pending[1]
    if not p then return end
    local f = cur[p.name]
    if not f then          -- that flow isn't loaded here (yet): wait a while for a chapter change, then give up
        -- The friend's story is in a chapter this game never went to: its own chapter start didn't happen (seen
        -- twice, 2026-11-27: the game that had refused a game over stayed behind, and no "chapter" event came
        -- because the friend's change didn't go through the hooked call). The flow's name says the chapter
        -- (c01_ -> Chapter1, c02_1_ -> Chapter2_1, c02_2_ -> Chapter2_2): after 8 s, go there the game's own way.
        if now - p.t > 8 and not p.ch_tried and not pending_chapter then
            p.ch_tried = true
            local to = coop8_flow_chapter(p.name)
            -- A story step only ever pulls this game FORWARD (2026-11-27 17:35): a game that changes chapter by itself
            -- keeps the old chapter's flows loaded beside the new one's (the owner's game had c02_5_ and c02_7_), so
            -- its old steps arrive too; following those took the bot from 2_7 back to 2_5. Going back to the hub
            -- (2_3 -> 2_6) comes through the friend's "chapter" event, not through here.
            -- Catching up, the latest chapter among the friend's waiting steps is the target (not each one on the way).
            local ch_of = coop8_flow_chapter
            for _, q in ipairs(flow_pending) do
                local qch = ch_of(q.name)
                if qch and coop8_chapter_rank(qch) > coop8_chapter_rank(to) then to = qch end
            end
            local here = 0
            for name in pairs(cur) do local c = ch_of(name) if c and coop8_chapter_rank(c) > here then here = coop8_chapter_rank(c) end end
            if to and to == coop8_entered_chapter then
                -- (p.ch_tried is set: no second try; the step is applied when the flow is back, or dropped after 60 s)
                log("flow " .. p.name .. " " .. p.node .. ": " .. to .. " is the chapter this game is in (its story is being swapped); waiting")
                return
            end
            if not to or coop8_chapter_rank(to) <= here then
                log("flow " .. p.name .. " " .. p.node .. ": a step of " .. tostring(to) .. ", not ahead of this game: dropped")
                table.remove(flow_pending, 1)
                return
            end
            local arr = to and find_all_story and find_all_story("app.ChapterFolderController") or nil
            local cfc = arr and arr[1]
            if cfc and safe(cfc.call, cfc, "existChapterFolder", to) == true and safe(cfc.call, cfc, "checkActive", to) ~= true then
                log("the friend's story is in " .. to .. " (flow " .. p.name .. "), which isn't loaded here: following")
                pending_chapter = { from = nil, to = to, t = now }
                p.t = now          -- the flow gets its 60 s again once the chapter is asked for
            end
        end
        if now - p.t > 60 then table.remove(flow_pending, 1) log("flow " .. p.name .. " " .. p.node .. ": not loaded here after 60 s, dropped") end
        return
    end
    if f.node == p.node then table.remove(flow_pending, 1) story_hop_t = now return end
    -- Walk there one node at a time with the game's own "next", as playing would. Putting the tree straight on a
    -- later node (the load path, changeProgressiveNumber(node, true)) skipped a node's work: bot B froze three times
    -- at c02_1_Main 1300 -> 1400 when 1350 was skipped (2026-11-27). The jump is only for a node that is not ahead.
    local ahead, n, hops = false, f.node, 0
    while n and hops < 40 do
        n = next_of(f.bt, n)
        hops = hops + 1
        if n == p.node then ahead = true break end
    end
    -- and ours going on from theirs: we're past the friend's step (see coop8_story_step_action)
    local behind = false
    if not ahead then
        local m2, hops2 = p.node, 0
        while m2 and hops2 < 40 do
            m2 = next_of(f.bt, m2)
            hops2 = hops2 + 1
            if m2 == f.node then behind = true break end
        end
    end
    local act = coop8_story_step_action(ahead, behind, f.node, p.node, (not ahead and not behind) and has_node(f.bt, p.node) or nil)
    if act == "push" then
        -- The 90 s below count from the last step this flow made, not from when the friend's step arrived
        -- (2026-11-28, drop-in bot test: catching up c02_1_Main 550 -> 1800 walked ~15 nodes and scenes, and the
        -- step was dropped at 1400 although it was still moving).
        if p.last_node ~= f.node then p.last_node, p.t = f.node, now story_hop_t = now end
        -- Not in the middle of our own scene: the friend's scene may have ended a moment before ours (coop8_story_scene_wait).
        if coop8_scene_holds(now) then
            p.t, p.free_t = now, nil -- time spent in a scene of ours doesn't count against the 90 s below
            local skippable, names = can_skip(), coop8_running_scene_names()
            p.scene_t = coop8_story_scene_since(scene_waited, table.concat(names, " "), now)
            local wait = coop8_story_scene_wait(names, skippable, coop8_join_role ~= nil and coop8_join_role() == "joiner")
            if wait == math.huge and not p.played_said then
                p.played_said = true log("flow " .. p.name .. " " .. p.node .. " waits: our player is in " .. table.concat(names, ", ") .. ", which only they can end")
            end
            if skippable and wait ~= math.huge then
                -- the friend is past this scene (watched it faster, or skipped it): skip ours, then go on
                if now - p.scene_t > 3 and now - (p.skip_t or -100) > 5 then p.skip_t = now skip_here("the friend's story is ahead") end
            end
            if now - p.scene_t < wait then return end
        end
        -- Only once this game has settled after a load (coop8_settled: 6 s in play). Playtest 2026-11-30: the friend
        -- pressed F after loading into the barn siege and got three story steps in 0.5 s, with 14 props and a lycan's
        -- death in the same second, and crashed 0.6 s later.
        if not coop8_settled(now) then return end
        if not coop8_story_push_ok(coop8_weapons_holding_prop and coop8_weapons_holding_prop() == true) then
            if not p.prop_said then p.prop_said = true log("flow " .. p.name .. ": our player holds a story prop, the friend's " .. p.node .. " waits") end
            p.t, p.free_t = now, nil -- (its 90 s don't run out while we play our own sequence)
            return
        end
        -- (counted from when nothing of ours is in the way any more: a step that came during a scene of ours had its wait used up, review 2026-12-24)
        p.free_t = p.free_t or now
        if now - p.free_t < 11 and coop8_story_step_scene_wait(now - p.free_t, (friend_far(p.from) or 0) > SCENE_FAR, scene_there(p.from, now)) then return end
        if step_holds_us(p, f, now) then return end
        if p.pushed_from ~= f.node or now - (p.pushed_t or 0) > 5 then      -- once per node; again if nothing moved for 5 s
            p.pushed_from, p.pushed_t = f.node, now
            flow_applying[p.name] = next_of(f.bt, f.node)
            local m = sdk.get_managed_singleton("app.LevelFlowManager")
            local ok = m and pcall(m.call, m, "sendNextNode", p.name)
            log("flow " .. p.name .. " " .. f.node .. " -> " .. tostring(flow_applying[p.name]) .. " (friend is on " .. p.node .. "), ok=" .. tostring(ok))
        end
        -- (a scene of ours gets its own wait above first: the budget starts again when it is over)
        if p.scene_t and not coop8_scene_holds(now) then p.scene_t = nil end
        if now - p.t > 90 then table.remove(flow_pending, 1) log("flow " .. p.name .. ": couldn't reach " .. p.node .. " in 90 s (stuck at " .. f.node .. "), dropped") end
        return
    end
    if act == "jump" and not p.ahead_only and not coop8_settled(now) then return end    -- (the jump too: settled first)
    if act == "jump" and not p.ahead_only and step_holds_us(p, f, now) then return end
    table.remove(flow_pending, 1)
    story_hop_t = now
    if act == "drop" then
        if not ahead and not behind and tonumber(p.node) and tonumber(f.node) and tonumber(p.node) > tonumber(f.node) then
            log("flow " .. p.name .. " " .. p.node .. ": no such node in our story here: dropped")
            return
        end
        if not p.ahead_only then
            log("flow " .. p.name .. " " .. p.node .. ": we're past it (on " .. f.node .. "), not going back")
            -- Our own steps on this flow weren't sent while the friend's step waited here ("following" above): the
            -- friend's game hears where we are now, and follows if it is behind (review 2026-11-30).
            local more = false
            for _, q in ipairs(flow_pending) do if q.name == p.name then more = true end end
            if not more and coop8_send_event then coop8_send_event("flow " .. p.name .. " " .. f.node) end
        end
        return
    end
    if p.ahead_only then return end         -- a re-sync line for a step we're already past: nothing to do
    flow_applying[p.name] = p.node
    local ok = tonumber(p.node) and pcall(f.c.call, f.c, "changeProgressiveNumber", tonumber(p.node), true)
    log("flow " .. p.name .. " " .. f.node .. " -> " .. p.node .. " (friend's; not ahead of us, jumped), ok=" .. tostring(ok))
end

-- For drop-in (coop8_join.lua, 2026-11-28) ---------------------------------------------------------------------
-- The chapter this game stands in: the loaded story flows that are active (the same reading the chapter follow uses;
-- SceneTransitionManager.get_CurrentChapter isn't kept up by in-game chapter changes).
function coop8_current_chapter()
    if coop8_mercs_stage and coop8_mercs_stage() then return "Mercenaries" end       -- (a stage is one place to be together, as a chapter)
    local arr = find_all_story("app.ChapterFolderController")
    local cfc = arr and arr[1]
    local best, best_rank = nil, -1
    for name in pairs(coop8_story_flows and coop8_story_flows() or {}) do
        local ch = coop8_flow_chapter(name)
        if ch and (not cfc or safe(cfc.call, cfc, "checkActive", ch) == true) and coop8_chapter_rank(ch) > best_rank then
            best, best_rank = ch, coop8_chapter_rank(ch)
        end
    end
    return best
end
-- Ask for the friend's chapter the same way a "chapter" event from the friend does (all the same checks apply:
-- in play, settled, never back to an earlier main chapter).
function coop8_story_follow_chapter(to)
    if coop8_story_gen ~= GEN or not to then return end
    log("joining: going to the friend's " .. to)
    pending_chapter = { from = nil, to = to, t = os.clock() }
end
-- Story steps from the friend still waiting here (0 = caught up).
function coop8_story_pending_count() return #flow_pending + (pending_chapter and 1 or 0) end

-- A guest keeping up with the host (coop8_join.lua, owner 2026-12-05): its "storyask" is answered with our chapter
-- and the nodes of that chapter's story flows ("storyat"); the guest hands back to its story module only the steps it
-- is behind on (coop8_story_take).
local chapter_of_flow = coop8_flow_chapter
function coop8_story_sync_lines()
    local ch = coop8_current_chapter()
    if not ch then return {} end
    local out = { "chapternow " .. ch }
    for name, node in pairs(coop8_story_flows and coop8_story_flows() or {}) do
        if tostring(node) ~= "0" and chapter_of_flow(name) == ch then out[#out + 1] = "storyat " .. name .. " " .. tostring(node) end
    end
    return out
end
-- The host's step `node` of flow `name`, for a guest behind on it: queued like a re-sync line (forward only), once.
-- Returns whether it was queued.
function coop8_story_take(name, node)
    if coop8_story_gen ~= GEN then return false end
    for _, q in ipairs(flow_pending) do if q.name == name and q.node == tostring(node) then return false end end
    flow_pending[#flow_pending + 1] = { name = name, node = tostring(node), t = os.clock(), t0 = os.clock(), ahead_only = true }
    log("flow " .. name .. ": the host is on " .. tostring(node) .. ", taking its steps")
    return true
end

-- Re-sync: every story flow that has started here (coop8_ghost.lua asks after a link restart).
coop8_resync_providers = coop8_resync_providers or {}
coop8_resync_providers[#coop8_resync_providers + 1] = function()
    if coop8_story_gen ~= GEN then return nil end
    local out = {}
    local ch = coop8_current_chapter()
    if ch then out[#out + 1] = "chapternow " .. ch end       -- for a friend who is joining (coop8_join.lua)
    for name, node in pairs(coop8_story_flows and coop8_story_flows() or {}) do
        if tostring(node) ~= "0" then out[#out + 1] = "flowsync " .. name .. " " .. tostring(node) end
    end
    return out
end

-- The friend's: play it here when we can.
coop8_event_handlers = coop8_event_handlers or {}
if coop8_ev_words then coop8_ev_words(coop8_ev_any, "chapter chapternow skip flow flowsync scene") coop8_ev_words(coop8_ev_host, "storyask") end
coop8_event_handlers[#coop8_event_handlers + 1] = function(text, from)
    if coop8_story_gen ~= GEN then return end
    local was_in, to = text:match("^chapter (%S+) (%S+)$")
    if to then log("friend went to " .. to) pending_chapter = { from = was_in, to = to, t = os.clock() } return end
    if text == "skip" then                                            -- applied in the frame callback
        local rule = coop8_vote_rule_now and coop8_vote_rule_now() or "anyone"
        if coop8_vote_takes_skip == nil or coop8_vote_takes_skip(rule, coop8_event_running(os.clock())) then skip_wanted_t = os.clock() end
        return
    end
    if text == "storyask" then                                        -- a guest keeping up (above)
        local lines = coop8_story_sync_lines()
        if coop8_to then for i, l in ipairs(lines) do lines[i] = coop8_to(from, l) end end
        if #lines > 0 and coop8_send_events then coop8_send_events(lines, "the guest's story check") end
        return
    end
    local fnm, fnode = text:match("^flow (%S+) (%S+)$")
    if fnm then flow_pending[#flow_pending + 1] = { name = fnm, node = fnode, t = os.clock(), t0 = os.clock(), from = from } return end
    local snm, snode = text:match("^flowsync (%S+) (%S+)$")
    if snm then flow_pending[#flow_pending + 1] = { name = snm, node = snode, t = os.clock(), t0 = os.clock(), ahead_only = true, from = from } return end
    local name = text:match("^scene (%S+)$")
    if not name then return end
    -- Since story steps are shared (flow ...), each game starts a step's scenes itself. Playing the friend's scene
    -- here as well was by then only harmful: it replayed c21e000_01 on a game that was already past it, and that
    -- scene then never ended there (bots, 2026-11-27 07:53). Kept behind a switch for scenes that only an
    -- interaction starts; off until those are looked at one by one.
    if not REPLAY_FRIEND_SCENES then log("friend started " .. name .. " (not replayed here)") return end
    if played_here[name] then log("friend started " .. name .. " (played here already, not again)") return end
    -- (2026-11-29, owner) every cutscene is shared, wherever the players are: no distance limit any more; a scene
    -- that isn't loaded here pulls our player to the friend first (coop8_story_scene_action).
    log("friend started " .. name)
    pending[#pending + 1] = { name = name, t = os.clock(), from = from }
end

-- With more than one friend each tells the others which chapter it is in, when that changes or somebody comes: a game that
-- followed a chapter change says nothing by itself, and who can come and get us up depends on it (coop8_revive.lua; review
-- 2026-12-22). The host's re-sync says it too. Pure: the line, or nil; T remembers what was said to whom.
function coop8_story_where_line(T, many, ch, who)
    if not many then T.ch, T.who = nil, nil return nil end
    if not ch or (ch == T.ch and who == T.who) then return nil end
    T.ch, T.who = ch, who
    return "chapternow " .. ch
end
local where, where_t = {}, 0
local function tell_where(now)
    if now - where_t < 1 and now >= where_t then return end
    where_t = now
    local many = coop8_many_friends ~= nil and coop8_many_friends()
    if many and not (coop8_in_play and coop8_in_play()) then return end
    local line = coop8_story_where_line(where, many, many and coop8_current_chapter() or nil,
        many and tostring(coop8_slot_ids[1]) .. " " .. tostring(coop8_slot_ids[2]) .. " " .. tostring(coop8_slot_ids[3]) or nil)
    if line and coop8_send_event then coop8_send_event(line) end
end
re.on_frame(function()
    if coop8_story_gen ~= GEN then return end
    pcall(tell_where, os.clock())
    if skip_wanted_t then
        local nowk = os.clock()
        if nowk - skip_wanted_t > 15 then skip_wanted_t = nil
        elseif coop8_event_running(nowk) and can_skip() then skip_wanted_t = nil skip_here("the friend skipped it") end
    end
    pcall(coop8_settled, os.clock())        -- kept up to date here: story steps and props wait for it after a load
    local okf, errf = pcall(poll_flow, os.clock())
    if not okf then log("flow poll error: " .. tostring(errf)) end
    if pending_chapter then
        local pc = pending_chapter
        local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
        local cur = stm and safe(stm.call, stm, "get_CurrentChapter")
        local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
        local arr = safe(function() return scene:call("findComponents(System.Type)", sdk.typeof("app.ChapterFolderController")) end)
        local cfc = arr and (safe(coop8_elements, arr) or {})[1]
        local gem = event_manager()
        -- our own cutscene is still running and the friend has left the chapter: skip ours (never change under it).
        -- Only when a scripted chapter change follows (CHAPTER_JUMPS): with none, nothing changes under the scene, and
        -- skipping it only cut our cutscene short because the friend moved on (playtest review M4, 2026-11-29).
        if CHAPTER_JUMPS and coop8_event_running(os.clock()) and can_skip() and os.clock() - (pc.skip_t or -100) > 5 then
            pc.skip_t = os.clock()
            skip_here("the friend changed chapter")
        end
        if coop8_current_chapter and coop8_current_chapter() == pc.to then      -- our own chapter change came (the map with it)
            pending_chapter = nil
            log("reached " .. pc.to .. " ourselves")
            return
        end
        -- (2026-11-29) No scripted chapter changes: requestChangeChapter_InGame loads the new chapter's story but not
        -- its map (bot B next to the friend: a grey world with one torch; the owner's vineyard in the playtest). The
        -- player is told once and plays on; the story sharing keeps running (nothing pending blocks it) and our game
        -- gets there itself, map and all.
        if not CHAPTER_JUMPS then
            pending_chapter = nil
            -- (once per way, not per chapter: the village hub, Chapter2_6, is gone to four times - audit 2026-12-18)
            local way = tostring(pc.from) .. ">" .. pc.to
            if not told_chapters[way] then
                told_chapters[way] = true
                local msg = coop8_other_story(pc.to, coop8_current_chapter()) and "Your friend is playing another story (" .. coop8_chapter_label(pc.to) .. ")"
                    or "Your friend went on to " .. coop8_chapter_label(pc.to) .. ": play on to catch up"
                log(msg)
                if coop8_join_say then pcall(coop8_join_say, msg) end
            end
            return
        end
        local decision = coop8_story_follow_decision(own_step_t and (os.clock() - own_step_t) or nil, os.clock() - pc.t)
        if decision == "wait" and not pc.wait_logged then
            pc.wait_logged = true
            log("the friend went to " .. pc.to .. "; our own story moved " .. string.format("%.0f", os.clock() - own_step_t) .. " s ago: waiting for our own chapter change (it loads the map)")
        end
        if decision == "follow" and cfc and not coop8_scene_holds(os.clock())
            and not safe(cfc.call, cfc, "get_isRunningInGameChapterJump")
            and in_play() and chapter_settled(os.clock()) and coop8_settled(os.clock()) then
            pending_chapter = nil
            applying_chapter = pc.to
            -- "from" must be the chapter that is really loaded here. SceneTransitionManager.get_CurrentChapter is
            -- not kept up by this kind of change (it still said Chapter1 in a game standing in Chapter2_1): asking
            -- for Chapter1 -> Chapter2_2 from there crashed the game (bot B, 2026-11-27 11:24). The loaded story
            -- flows say where we are (c02_1_... = Chapter2_1); then the friend's "from"; the manager's word last.
            local mine = nil
            for name in pairs(coop8_story_flows and coop8_story_flows() or {}) do
                local ch = coop8_flow_chapter(name)
                if ch and safe(cfc.call, cfc, "checkActive", ch) == true then mine = ch break end
            end
            if not mine and pc.from and safe(cfc.call, cfc, "checkActive", pc.from) == true then mine = pc.from end
            cur = mine or cur
            if cur == pc.to or pc.to == coop8_entered_chapter then applying_chapter = nil log("already in " .. pc.to) return end
            -- Forward only (2026-11-27 14:17): during a fast-forward the owner's game had just reached Chapter2_1 while
            -- the bot's was still in Chapter1; a late c01_Main step from the bot made the owner's game "follow" back
            -- to Chapter1 mid-load, and it crashed (c0000005). A game never goes back to an earlier chapter here.
            -- (Only the main number counts: Chapter2_6 is a hub the side chapters 2_3, 2_4... are entered from and
            -- come back to, so 2_6 -> 2_3 is forward in play; 2_1 -> 1 was the crash.)
            if not coop8_story_chapter_follow_allowed(cur, pc.to) then
                applying_chapter = nil
                log("not following the friend back to " .. pc.to .. " (we are in " .. tostring(cur) .. ")")
                return
            end
            local ok = pcall(cfc.call, cfc, "requestChangeChapter_InGame", tostring(cur or pc.from), pc.to)
            applying_chapter = nil
            pending = {}      -- scenes of the chapter we left
            if ok then coop8_last_chapter_ask = { to = pc.to, t = os.clock() } end
            if ok and cur and cur ~= pc.to then coop8_left_chapters[cur] = os.clock() coop8_left_chapters[pc.to] = nil end
            -- story steps still waiting for flows of other chapters are stale now
            for i = #flow_pending, 1, -1 do
                local fch = coop8_flow_chapter(flow_pending[i].name)
                if fch and fch ~= pc.to then table.remove(flow_pending, i) end
            end
            log("followed the friend to " .. pc.to .. " (from " .. tostring(cur) .. "), ok=" .. tostring(ok))
        elseif os.clock() - pc.t > 120 + CHAPTER_WAIT then
            pending_chapter = nil
            log("couldn't follow the friend to " .. pc.to .. " in 120 s")
        end
        return
    end
    if #pending == 0 then return end
    local p = pending[1]
    local now = os.clock()
    if now - p.t < SCENE_MIN_WAIT then return end
    if played_here[p.name] and played_here[p.name] > (p.got or p.t) - 2 then
        log(p.name .. ": this game played it itself meanwhile, not replayed") table.remove(pending, 1) return
    end
    if recent[p.name] and now - recent[p.name] < RESEND_GUARD then
        log(p.name .. ": already played here just now, not played again") table.remove(pending, 1) return
    end
    if coop8_story_scene_stale(p.got or p.t, now, pending[2] ~= nil) then
        log(string.format("%s: waited %.0f s here, the friend is past it, not played", p.name, now - (p.got or p.t))) table.remove(pending, 1) return
    end
    local gem = event_manager()
    if not gem then return end
    -- wait for our load or our current scene, and let our own story start this one itself
    if coop8_story_scene_hold(p, now, coop8_story_scene_ready(in_play() == true, coop8_settled(now) == true, coop8_scene_holds(now),
        coop8_weapons_holding_prop ~= nil and coop8_weapons_holding_prop() == true)) then return end
    local a, b = tostring(p.name):match("^c(%d)(%d)e")           -- c22e201_00 = a Chapter2_2 scene
    if not a then a, b = tostring(p.name):match("^c(10)(%d+)e") end
    local scene_ch = a and ("Chapter" .. a .. "_" .. b) or nil
    local mine = coop8_current_chapter and coop8_current_chapter()
    local other = coop8_story_scene_other_chapter(p.name, mine)
    local loaded, d = scene_loaded(p.name), not p.pulled and friend_far(p.from) or nil
    local near = nil
    if p.pulled_t then near = coop8_story_scene_near(now - p.pulled_t, on_ground()) end
    local act = coop8_story_scene_action(now - p.t, loaded, #flow_pending, p.pulled == true, other,
        coop8_story_scene_hop(p, now, near, story_hop_t), far_scene(p.from, d), near)
    if act == "wait" then return end
    if act == "drop" then log(p.name .. (other and ": a scene of " .. tostring(scene_ch) .. " (we are in " .. tostring(mine) .. "), not played here" or (": not loaded here " .. SCENE_LOAD_WAIT .. " s after moving to the friend, dropped"))) table.remove(pending, 1) return end
    if act == "pull" then
        -- (to the friend whose scene it is)
        local was = coop8_use and p.from and coop8_slots_on[p.from] and coop8_use(p.from) or nil
        local block = coop8_goto_block_now and coop8_goto_block_now(now)      -- (falling or just died: moved once they aren't)
        local ok = not block and coop8_go_to_friend ~= nil and pcall(coop8_go_to_friend, now)
        if was then coop8_use(was) end
        if block then return end
        p.pulled, p.pulled_t = true, now
        log(string.format("%s: %s (%.0f m away): moved to the friend for it, ok=%s", p.name, loaded and "far off" or "not loaded where we are", d or -1, tostring(ok)))
        return
    end
    table.remove(pending, 1)
    -- (2026-12-21) a guest doesn't carry Rose: she is lent to its arms for the host's scene, which expects her there
    if coop8_carry_scene_start then pcall(coop8_carry_scene_start, p.name) end
    applying = p.name
    local ok, err = pcall(gem.call, gem, "requestPlayEventImpl", p.name, nil, false, nil)
    applying = nil
    recent[p.name] = now
    log(p.name .. ": played here for the friend, ok=" .. tostring(ok) .. (ok and "" or (" " .. tostring(err))))
    if ok then coop8_replay_watch = { name = p.name, t = now } end
end)
-- the running scenes and the cut each is at ("c100e010_00 8"), or nil
function coop8_story_cut_now()
    local out = {}
    for _, g in ipairs(event_managers()) do
        if not is_pool_manager(g) then
            local list = safe(g.get_field, g, "_RunningEventHandleList")
            for i = 0, (list and safe(list.call, list, "get_Count") or 0) - 1 do
                local h = safe(list.call, list, "get_Item", i)
                local wk = h and safe(h.get_field, h, "_EventPlayerWork")
                local n = wk and coop8_alive(wk) and safe(wk.get_field, wk, "CutNo")
                if n then out[#out + 1] = handle_name(h) .. " " .. tostring(n) end
            end
        end
    end
    return out[1] and table.concat(out, ", ") or nil
end
-- watchdog for replayed scenes
re.on_frame(function()
    if coop8_story_gen ~= GEN then return end
    local w = coop8_replay_watch
    if not w then return end
    local now = os.clock()
    if not coop8_event_running(now) and now - w.t > 5 then coop8_replay_watch = nil return end
    if now - (w.look or -100) < 1 then return end
    w.look = now
    if coop8_story_scene_stuck(w, now, coop8_story_cut_now()) then
        coop8_replay_watch = nil
        local ok = coop8_skip_scene and coop8_skip_scene("a replayed scene stood still for " .. REPLAY_WATCHDOG .. " s")
        log(w.name .. ": replayed scene on the same cut for " .. REPLAY_WATCHDOG .. " s, skip asked: " .. tostring(ok))
    end
end)
-- Window shortcuts (playtest 2026-12-19). The first lycan house (Chapter2_1, the radio house): during the fight a
-- lycan rips the boards off its back window, and both players climbed out through it. The house's step
-- (c02_1_BarnFirstHouse 400) waits for a trigger just outside the FRONT door (its apn_trg), so the siege stood still
-- until they walked round to the door. So from the fight (250) until that trigger has fired (500) a player INSIDE the
-- house can't climb out of a window; climbing in from outside is as before, and every window is free again once the
-- step has moved on (the game's own climb tutorial uses that back window at c02_1_BarnMain 400).
-- The house in the frame of the game's own zone for it (c02_1_House1_HouseZone: centre -27.84, 174.56, axes
-- u = (0.392, -0.920), w = (0.920, 0.392)); its walls at u -5.89 (back window) / 4.98 (front door), w -3.42 / 3.68
-- (bot A 2026-12-20). A window climb starts inside app.PlayerTerrainMoveChecker.checkWindow (one "true" and the
-- vault is on: changing its answer afterwards doesn't stop it, bot A at the climb tutorial's window), so a refused
-- climb skips the check itself.
--   coop8_story_window_blocked(flows, x, y, z)       flows = coop8_story_flows() (name -> node)
coop8_story_window_rules = {
    { flow = "c02_1_BarnFirstHouse", from = 250, before = 500, cx = -27.84, cz = 174.56, ux = 0.392, uz = -0.920,
      u0 = -5.75, u1 = 4.85, w0 = -3.30, w1 = 3.55, y0 = -46.2, y1 = -38.5 },
}
function coop8_story_window_blocked(flows, x, y, z)
    if type(flows) ~= "table" or not (x and y and z) then return false end
    for _, r in ipairs(coop8_story_window_rules or {}) do
        local node = tonumber(flows[r.flow])
        if node and node >= r.from and node < r.before and y >= r.y0 and y <= r.y1 then
            local dx, dz = x - r.cx, z - r.cz
            local u = dx * r.ux + dz * r.uz
            local w = dx * -r.uz + dz * r.ux
            if u >= r.u0 and u <= r.u1 and w >= r.w0 and w <= r.w1 then return true end
        end
    end
    return false
end
-- (checkWindow runs every frame, often several times: the answer is kept 0.25 s, the flows 1 s; coop8_story_window_any: dev
-- only, the block in a game that isn't in a session too)
local win = { t = -100, ans = false, flows = nil, flows_t = -100, logged = -100 }
function coop8_story_window_skip()
    if coop8_story_gen ~= GEN then return false end
    local now = os.clock()
    if now - win.t < 0.25 then return win.ans end
    win.t, win.ans = now, false
    -- (in co-op only, like the no-pause: a game played alone stays as the game made it)
    if not (coop8_join_role and coop8_join_role() ~= nil) and not coop8_story_window_any then return false end
    local pm = sdk.get_managed_singleton("app.PropsManager")
    local go = pm and safe(pm.get_field, pm, "<Player>k__BackingField")
    local tr = go and safe(go.call, go, "get_Transform")
    local p = tr and safe(tr.call, tr, "get_Position")
    if not p then return false end
    if now - win.flows_t > 1 then win.flows, win.flows_t = coop8_story_flows(), now end
    win.ans = coop8_story_window_blocked(win.flows, p.x, p.y, p.z)
    if win.ans and now - win.logged > 10 then
        win.logged = now
        log("window climbs refused here: the house's story step waits for its front door")
    end
    return win.ans
end
if not coop8_story_window_hooked then
    coop8_story_window_hooked = true
    for _, tn in ipairs({ "app.PlayerTerrainMoveChecker", "app.PlayerTerrainMoveCheckerTPS", "app.PlayerTerrainMoveCheckerPl4000" }) do
        local td = sdk.find_type_definition(tn)
        local m = td and td:get_method("checkWindow")
        if m then
            sdk.hook(m, function(args)
                local ok, skip = pcall(function() return coop8_story_window_skip ~= nil and coop8_story_window_skip() end)
                if ok and skip == true then
                    thread.get_hook_storage().win_skip = true
                    return sdk.PreHookResult.SKIP_ORIGINAL
                end
            end, function(ret)
                local st = thread.get_hook_storage()
                if st.win_skip then st.win_skip = nil return sdk.to_ptr(0) end
                return ret
            end)
        end
    end
end
log("loaded (generation " .. GEN .. ")")
