-- coop8_areas.lua: village-coop, the parts of the world the story itself loads (v0.6.4). Some are not loaded by where a player is but by a step of
-- the story, mostly as the player walks through a zone of that step (app.RequestAsyncFolderAction -> app.AsyncFolderControlManager): enemies' pools,
-- sets of scenes, whole floors of Shadows of Rose. A step the friend took first is gone here with its zone, and what it would have loaded never came.
-- Events:
--   afold <chapter> <key> <a|l|d|u>    our game's story asked for this part: activate, load, deactivate, unload
-- What the friend's game loads is loaded here at once, unless our own story has already loaded it or put it away. What it puts away stays here till our
-- player stands with theirs: the one behind may be in it. A part of a chapter we haven't come to waits for us (coop8_areas.later). A load of ours
-- (Restart too) forgets it all: the world is the save's again.
--   aroom <room>                       the room our player is in, by our game's word (app.EnvSceneManager)
-- A room is loaded as the player steps onto its floor or a neighbour's. Moved beside a friend far off ("Go to my friend", a join, the friend's
-- scene), our player finds neither: a white nothing that never fills (bots 2026-12-24). Then our game is told the friend's room till it is there.
-- Not shared: requests by a player's place or for one player only (the bridges, the Duke's talk); they don't come from the story's action.
-- Pure:
--   coop8_areas_room(st, see, now)            -> "ask" for the friend's room, "end" the asking, or nil (st: kept between looks)
--   coop8_areas_beside(me, drawn, told)       -> is that friend beside us
--   coop8_areas_hear(s, key, kind, slot, now) -> what to ask for now, or nil (kept in s.off; s.ours: our own story's last word on each)
--   coop8_areas_hold(s, ch, key, kind, slot)  -> kept for that chapter; coop8_areas_arrive(s, ch, now) -> what to ask for as we come there
--   coop8_areas_chapter(s, read)              -> true as the chapter changes (s.chapter); another one counts when read twice
--   coop8_areas_off_due(flat, up, scene)      -> may what is kept be put away now (flat, up: m to that friend; nil: not to be seen)
local GEN = (coop8_areas_gen or 0) + 1
coop8_areas_gen = GEN
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local ref_log = log
local function log(msg) if ref_log then pcall(ref_log.info, "[coop8_areas] " .. tostring(msg)) end end
local ASK = { a = "requestActivate", l = "requestLoad", d = "requestDeactivate", u = "requestUnload" }

function coop8_areas_hear(s, key, kind, slot, now)
    if kind == "a" or kind == "l" then s.off[key] = nil return not s.ours[key] and kind or nil end
    if s.ours[key] ~= "d" and s.ours[key] ~= "u" then s.off[key] = { kind = kind, slot = slot, t = now } end
    return nil
end
function coop8_areas_hold(s, ch, key, kind, slot)
    s.later[ch] = s.later[ch] or {}
    s.later[ch][key] = { kind = kind, slot = slot }
end
function coop8_areas_arrive(s, ch, now)
    local out = {}
    for key, w in pairs(s.later[ch] or {}) do
        local kind = coop8_areas_hear(s, key, w.kind, w.slot, now)
        if kind then out[#out + 1] = { key = key, kind = kind } end
    end
    s.later[ch] = nil
    return out
end
function coop8_areas_chapter(s, read)
    if read == nil or read == s.chapter then s.next_ch = nil return false end
    if s.chapter ~= nil and s.next_ch ~= read then s.next_ch = read return false end
    s.chapter, s.next_ch = read, nil
    return true
end
function coop8_areas_off_due(flat, up, scene)
    return scene ~= true and flat ~= nil and up ~= nil and flat < 12 and math.abs(up) < 4
end
--   see: lost (no ground under our player), near (beside that friend), room (theirs), ours, here (their room is loaded;
--   nil: no such folder), over (the room somebody has set by hand, "" none), scene
function coop8_areas_room(st, see, now)
    if st.asked then
        if see.over ~= st.asked then st.asked, st.here_t = nil, nil return nil end       -- (the game has set one of its own: not ours to end)
        st.here_t = see.here == true and (st.here_t or now) or nil
        if st.here_t and now - st.here_t >= 1.0 then st.asked, st.here_t = nil, nil return "end" end
        if now - st.asked_t > 15 then st.asked, st.here_t, st.not_before = nil, nil, now + 30 return "end" end
        return nil
    end
    local want = see.lost and see.near and see.room ~= nil and see.room ~= see.ours and see.here == false and see.over == "" and not see.scene
        and now >= (st.not_before or 0)
    if not want then st.t = nil return nil end
    st.t = st.t or now
    if now - st.t < 0.5 then return nil end
    st.t, st.asked, st.asked_t = nil, see.room, now
    return "ask"
end
-- me: our place; drawn: their body here ({x,y,z}); told: their game's word ({px,py,pz}). In a scene of theirs the body is hidden, and our player, moved to
-- them for it, waited 8 s in nothing: their room wasn't asked for (bots 2026-12-30)
function coop8_areas_beside(me, drawn, told)
    local f = drawn or told and { x = told.px, y = told.py, z = told.pz }
    return f ~= nil and f.x ~= nil and (me.x - f.x) ^ 2 + (me.z - f.z) ^ 2 <= 64 and math.abs(me.y - f.y) <= 2.5
end
-- (kept over a reload of this script; a new chapter starts anew)
coop8_areas = coop8_areas or { ours = {}, off = {}, q = {}, applied = 0 }
local M = coop8_areas
M.rooms, M.room_st, M.later, M.say = M.rooms or {}, M.room_st or {}, M.later or {}, M.say or {}
local function forget() M.ours, M.off, M.q, M.say = {}, {}, {}, {} end
-- (the flows we stand in, not coop8_entered_chapter: a loaded save never sets that one, review 2026-12-24)
local ch_t = -100
local function chapter_look(now)
    -- (reading it searches the scene: seldom, but at once when something waits for it)
    if now >= ch_t and now - ch_t < ((M.say[1] or M.next_ch or not M.chapter) and 0.5 or 5.0) then return end
    ch_t = now
    if not coop8_areas_chapter(M, coop8_current_chapter and coop8_current_chapter() or nil) then return end
    M.ours, M.off, M.q = {}, {}, {}
    for _, w in ipairs(coop8_areas_arrive(M, M.chapter, now)) do M.q[#M.q + 1] = w end
end
coop8_world_jump_listeners = coop8_world_jump_listeners or {}
coop8_world_jump_listeners.areas = function() forget() M.chapter, M.next_ch, M.room = nil, nil, nil end

-- the game's own requests, seen from its story action only
local in_story, applying = false, false
function coop8_areas_story(on) in_story = on end
function coop8_areas_asked(kind, key)
    if applying or not in_story then return end
    M.off[key] = nil
    if M.ours[key] == kind then return end               -- (the action asks on every frame till it is done)
    M.ours[key] = kind
    log("our story asks: " .. ASK[kind] .. " " .. key)
    M.say[#M.say + 1] = { key = key, kind = kind }       -- (said at the next look, with the chapter we stand in)
end
if not coop8_areas_hooked then
    local act, mgr = sdk.find_type_definition("app.RequestAsyncFolderAction"), sdk.find_type_definition("app.AsyncFolderControlManager")
    local up = act and act:get_method("update")
    if up and mgr then
        coop8_areas_hooked = true
        sdk.hook(up, function() pcall(coop8_areas_story, true) end, function(ret) pcall(coop8_areas_story, false) return ret end)
        for kind, name in pairs(ASK) do
            local m = mgr:get_method(name)
            if m then sdk.hook(m, function(args)
                local ok, e = pcall(function() coop8_areas_asked(kind, string.format("%d", sdk.to_int64(args[3]) & 0xFFFFFFFF)) end)
                if not ok then log("asked: " .. tostring(e)) end
            end, function(ret) return ret end)
            else log(name .. " not found") end
        end
    else log("the story's folder action not found: a part of the world the friend's story loads may be missing here") end
end

local function ask(kind, key, why)
    local mgr = sdk.get_managed_singleton("app.AsyncFolderControlManager")
    if not mgr then return end
    applying = true
    local ok, e = pcall(mgr.call, mgr, ASK[kind] .. "(System.UInt32)", tonumber(key))
    applying = false
    M.applied = M.applied + 1
    log(why .. ": " .. ASK[kind] .. " " .. key .. ", ok=" .. tostring(ok) .. (ok and "" or " " .. tostring(e)))
end
local function off_look()
    if next(M.off) == nil or not coop8_each_friend or not coop8_ghost_where then return end
    local pm = sdk.get_managed_singleton("app.PropsManager")
    local me = pm and safe(pm.get_field, pm, "<Player>k__BackingField")
    local tr = me and safe(me.call, me, "get_Transform")
    local p = tr and safe(tr.call, tr, "get_Position")
    if not p then return end
    local scene = coop8_event_running ~= nil and coop8_event_running(os.clock()) == true
    coop8_each_friend(function()
        local f = coop8_ghost_where()
        if not f or not coop8_areas_off_due(((p.x - f.x) ^ 2 + (p.z - f.z) ^ 2) ^ 0.5, p.y - f.y, scene) then return end
        for key, w in pairs(M.off) do
            if w.slot == (coop8_slot or 1) then M.off[key], M.ours[key] = nil, nil ask(w.kind, key, "the friend is past it, and we are with them") return end   -- (one a look)
        end
    end)
end
local function text_of(em, name) local v = safe(em.get_field, em, name) return v ~= nil and tostring(v) or "" end
local function room_here(name)
    local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    local f = sc and safe(sc.call, sc, "findFolder(System.String)", name)
    return f and safe(f.call, f, "get_Active")
end
local function room_look(now)
    local em = sdk.get_managed_singleton("app.EnvSceneManager")
    local pm = sdk.get_managed_singleton("app.PropsManager")
    local me = pm and safe(pm.get_field, pm, "<Player>k__BackingField")
    local tr = me and safe(me.call, me, "get_Transform")
    local p = tr and safe(tr.call, tr, "get_Position")
    if not em or not p then return end
    -- (the game keeps the last room's name where there is no ground: only standing on it is our word good, 2026-12-24)
    local mc = safe(me.call, me, "getComponent(System.Type)", sdk.typeof("app.MoveController"))
    local lost = mc ~= nil and safe(mc.get_field, mc, "<IsFoundGround>k__BackingField") == false
    local ours, over = text_of(em, "CurrentRoom"), text_of(em, "OverrideCurrentRoom")
    if mc and not lost and over == "" and ours ~= "" and ours ~= M.room then
        M.room = ours
        if coop8_send_event then coop8_send_event("aroom " .. ours) end
    end
    if not lost and not M.room_st.asked then M.room_st.t = nil return end
    local see = { lost = lost, ours = ours, over = over, near = false, scene = coop8_event_running ~= nil and coop8_event_running(now) == true }
    if M.room_st.asked then see.here = room_here(M.room_st.asked)
    elseif coop8_each_friend and coop8_ghost_where then
        coop8_each_friend(function()
            local slot = coop8_slot or 1
            local room = M.rooms[slot]
            if see.near or not room or not coop8_areas_beside(p, coop8_ghost_where(), coop8_friend_pos and coop8_friend_pos(now, slot)) then return end
            see.near, see.room, see.here = true, room, room_here(room)
        end)
    end
    local asked = M.room_st.asked
    local what = coop8_areas_room(M.room_st, see, now)
    if what == "ask" then
        log("no ground beside the friend, their room isn't loaded here: " .. see.room .. " (ours by the game: " .. ours .. "), ok="
            .. tostring((pcall(em.call, em, "requestOverrideCurrentRoom(System.String)", see.room))))
    elseif what == "end" then
        log("the friend's room " .. tostring(asked) .. (see.here and " is here" or " did not come") .. ", ok=" .. tostring((pcall(em.call, em, "endOverrideCurrentRoom()"))))
    end
end
local look_t = 0
re.on_application_entry("UpdateBehavior", function()
    if coop8_areas_gen ~= GEN then return end
    local now = os.clock()
    if now - look_t < 0.25 and now >= look_t then return end
    look_t = now
    local ok, e = pcall(function()
        if coop8_settled ~= nil and coop8_settled(now) ~= true then return end
        chapter_look(now)
        if M.chapter and M.say[1] and not M.next_ch then
            for _, w in ipairs(M.say) do
                M.ours[w.key] = w.kind
                if coop8_send_event then coop8_send_event(string.format("afold %s %s %s", M.chapter, w.key, w.kind)) end
            end
            M.say = {}
        end
        room_look(now)
        local w = table.remove(M.q, 1)
        if w then ask(w.kind, w.key, "the friend's story loaded it") else off_look() end
    end)
    if not ok and (not coop8_err_new or coop8_err_new("areas", e)) then log("error: " .. tostring(e)) end
end)

coop8_event_handlers = coop8_event_handlers or {}
coop8_event_handlers[#coop8_event_handlers + 1] = function(text, from)
    if coop8_areas_gen ~= GEN then return end
    local room = text:match("^aroom ([%w_]+)$")
    if room then M.rooms[from or coop8_slot or 1] = room return end
    local ch, key, kind = text:match("^afold (%S+) (%d+) ([aldu])$")
    if not ch then return end
    local slot, now = from or coop8_slot or 1, os.clock()
    if ch ~= M.chapter then coop8_areas_hold(M, ch, key, kind, slot) return end
    local what = coop8_areas_hear(M, key, kind, slot, now)
    if what then M.q[#M.q + 1] = { key = key, kind = what } end
end
if coop8_ev_words then coop8_ev_words(coop8_ev_any, "afold aroom") end
coop8_resync_providers = coop8_resync_providers or {}
coop8_resync_providers[#coop8_resync_providers + 1] = function()
    if coop8_areas_gen ~= GEN or not M.chapter then return nil end
    local out = {}
    for key, kind in pairs(M.ours) do if kind == "a" or kind == "l" then out[#out + 1] = string.format("afold %s %s %s", M.chapter, key, kind) end end
    return out
end
coop8_resync_providers[#coop8_resync_providers + 1] = function()
    if coop8_areas_gen ~= GEN or not M.room then return nil end
    return { "aroom " .. M.room }
end
-- (where we stand is each player's own to say, to every friend: a guest joining beside another guest, review 2026-12-24)
coop8_resync_personal = coop8_resync_personal or {}          -- (this file loads before coop8_ghost.lua)
coop8_resync_personal[coop8_resync_providers[#coop8_resync_providers]] = true
log("loaded (generation " .. GEN .. ")")
