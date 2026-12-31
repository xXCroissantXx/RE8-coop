-- coop8_revive.lua: village-coop, downed and revive. Design from Molded Together's coop_revive.lua (RE7).
-- In co-op a fatal hit doesn't end your game: you go down (held in place on 1 health, can't die) until your friend
-- stands next to you for a few seconds, which gets you back up with some health. If you're both down, or nobody
-- comes within DOWN_LIMIT seconds, it's the game's normal death. Without a friend connected deaths are untouched.
-- RE8 facts (NOTES.md, 2026-11-27):
--   * the player's health is an app.DamageController (player updater -> get_playerstatus -> get_damageController,
--     max 1000); the game asks canDie(DamageInfo) before a hit kills. Answering "no" for our player's controller
--     keeps them alive (the same hook the bots' god mode uses).
--   * setHealth(Single, Single) and addManualDamage(GameObject, Single) take floats only.
-- Events (coop8_ghost.lua's reliable channel):
--   down        I went down          up        I'm back up          gameover    I died for real
-- Never SKIPs the hooked method: only its answer is changed.

local GEN = (coop8_revive_gen or 0) + 1
coop8_revive_gen = GEN
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local ref_log = log
local function log(msg) if ref_log then pcall(ref_log.info, "[coop8_revive] " .. tostring(msg)) end end

local REVIVE_DIST = 2.8     -- m
local REVIVE_TIME = 3.0     -- s next to you
local REVIVE_HEALTH = 0.35  -- of max health
local DOWN_LIMIT = 90       -- s alone before it's a real death
local DEAD_HOLD = 30        -- s a friend who died for real can't be the one who is "up"

coop8_revive = coop8_revive or {}
local R = coop8_revive
R.downed, R.down_t, R.pos, R.near_t = false, 0, nil, nil
R.friend_down, R.friend_down_t, R.friend_dead_t = false, 0, -1000
R.allow_death, R.allow_t = false, nil
R.downs = R.downs or 0
R.ups = R.ups or 0
R.msg, R.msg_t = "", -100

-- Parties of up to 4 (2026-12-22): what is known of a friend is each friend's own (coop8_use in coop8_ghost.lua). One of
-- them who can come is enough to wait for; the real death comes when nobody can.
if coop8_slot_fields then
    coop8_slot_fields("revive", R, { "friend_down", "friend_down_t", "friend_dead_t", "friend_ch", "no_friend_t", "friend_hp",
        "friend_hp_t", "fpose", "fpose_t", "fpose_ask" }, function() return { friend_down = false, friend_down_t = 0, friend_dead_t = -1000 } end)
    for _, w in ipairs({ "down", "up", "gameover", "hp" }) do coop8_ev_any[w] = true end
end
local function each_friend(f, ...) if coop8_each_friend then return coop8_each_friend(f, ...) end return f(...) end
local function any_friend(f, ...) if coop8_any_friend then return (coop8_any_friend(f, ...)) end return f(...) end

local function note(m) R.msg, R.msg_t = m, os.clock() log(m) end
local function send(text) if coop8_send_event then coop8_send_event(text) log("sent: " .. text) end end

local function player()
    local p = sdk.get_managed_singleton("app.PropsManager")
    return p and safe(p.get_field, p, "<Player>k__BackingField")
end
-- Our player's damage controller, looked up again whenever the player object changes (loads, retries).
local dc_for, dc_cached = nil, nil
local function player_dc()
    local go = player()
    if not go then dc_for, dc_cached = nil, nil return nil end
    local a = safe(go.get_address, go)
    if a ~= dc_for or dc_cached == nil then
        dc_for, dc_cached = a, nil
        local comps = safe(go.call, go, "get_Components")
        local list = comps and safe(coop8_elements, comps) or {}
        for _, c in ipairs(list) do
            local st = safe(c.call, c, "get_playerstatus")
            if st then dc_cached = safe(st.call, st, "get_damageController") break end
        end
    end
    return dc_cached
end

-- What dies when we do: the mech while we ride one (coop8_mech.lua), else our player -> object, damage controller, the mech or nil
local function body()
    local m = coop8_mech_own and coop8_mech_own() or nil
    if m then return m.go, m.dc, m end
    return player(), player_dc(), nil
end
-- How near the friend has to come: mechs are too wide to stand 2.8 m apart. Pure.
function coop8_revive_reach(in_mech) return in_mech and 9.0 or REVIVE_DIST end
local function player_status()
    local go = player()
    local comps = go and safe(go.call, go, "get_Components")
    for _, c in ipairs(comps and safe(coop8_elements, comps) or {}) do
        local st = safe(c.call, c, "get_playerstatus")
        if st then return st end
    end
end
local function clear_game_over_flag()
    local st = player_status()
    if st and safe(st.call, st, "get_isGameOver") == true then pcall(st.call, st, "set_isGameOver", false) end
end

local function friend_sample(now) return coop8_friend_pos and coop8_friend_pos(now) or nil end
-- A friend's "down" with nothing after it ("up" / "gameover") for DOWN_LIMIT + 10 s is a lost message: dropped.
-- Checked every frame and before our own fatal hit (2026-12-01 suite: it was only checked when we went down, which a
-- friend "down" stops from happening, so bot B kept a lost one 10 min: the friend's body sitting, our revive off).
-- Down and waiting: when it is over (nil: wait on). The friend's game gone for GONE_LIMIT s (they quit, the line broke:
-- a load of theirs is shorter) ends it too: before, 90 s on the ground for nobody (review 2026-12-21). Pure.
local GONE_LIMIT = 40
-- (no_limit: The Mercenaries, 2026-12-22: the mode's own clock is the limit there)
function coop8_revive_give_up(down_for, gone_for, no_limit)
    if down_for > DOWN_LIMIT and not no_limit then return "nobody came in " .. DOWN_LIMIT .. " s" end
    if (gone_for or 0) > GONE_LIMIT then return "the friend's game has been gone for " .. GONE_LIMIT .. " s" end
end
-- When somebody was last able to come: with one friend that isn't asked (always now). Pure.
function coop8_revive_up_seen(party, up, seen, now) return (not party or up) and now or seen or now end
local function mercs() return coop8_mercs_here ~= nil and coop8_mercs_here() == true end
local function gone_for(now) return R.no_friend_t and now - R.no_friend_t or 0 end
local function all_gone_for(now)          -- how long there has been nobody at all
    local least = math.huge
    each_friend(function() least = math.min(least, gone_for(now)) end)
    return least
end
local function drop_stale_friend_down(now)
    if R.friend_down and (now - R.friend_down_t > DOWN_LIMIT + 10 or gone_for(now) > GONE_LIMIT) then
        R.friend_down = false
        log(string.format("the friend's down is %.0f s old with nothing after it: dropped", now - R.friend_down_t))
    end
end
-- Can the friend come and get us up (audit 2026-12-18)? Their body is here, they aren't down, they didn't die for real in
-- the last DEAD_HOLD s, and they are in our chapter: a friend in another chapter (their "chapter" / "chapternow" lines,
-- or a joiner behind / ahead of the host, coop8_join_apart) is on another map, and we waited 90 s down for nothing.
-- Unknown chapters (an older friend, the scene between 3_1 and 3_2) count as here, as before. Pure.
function coop8_revive_friend_can_come(here, friend_down, dead_ago, friend_ch, my_ch, apart)
    if not here or friend_down or apart then return false end
    if dead_ago < DEAD_HOLD then return false end
    if friend_ch and my_ch and friend_ch ~= my_ch then return false end
    return true
end
local function one_up(now)
    drop_stale_friend_down(now)
    local my_ch = coop8_current_chapter and coop8_current_chapter() or nil
    local apart = coop8_join_apart ~= nil and coop8_join_apart() == true
    -- (in The Mercenaries only somebody playing in our own run can come)
    if mercs() and coop8_mercs_fights and not coop8_mercs_fights(coop8_slot or 1) then return false end
    return coop8_revive_friend_can_come(friend_sample(now) ~= nil, R.friend_down, now - R.friend_dead_t, R.friend_ch, my_ch, apart)
end
local function friend_up(now) return any_friend(one_up, now) == true end
-- Our own death by the game (the friend was down, or couldn't come) is told as "gameover" once (audit 2026-12-18: only
-- the mod's own real death was; the friend who was down waited on, and our dead body standing next to them got them up).
-- "tell", "rearm" (alive again) or nil. Pure.
function coop8_revive_tell_death(dead, told, allow_death, downed)
    if dead then
        if told or allow_death or downed then return nil end
        return "tell"
    end
    return told and "rearm" or nil
end
-- While down, a scene or a load holds the 90 s and our place (audit 2026-12-18: the limit ran on, our player was pulled
-- back to where it fell and its fall clip forced, all under the scene). Pure.
function coop8_revive_down_hold(scene, in_play) return scene == true or in_play ~= true end
local function should_go_down(now)
    if coop8_revive_off then return false end       -- dev switch (the bots' god mode sets it)
    if R.allow_death then return false end
    if R.downed then return true end                -- already down: no dying while we wait
    if coop8_mech_boat_lost and coop8_mech_boat_lost() then return false end
    return friend_up(now)                           -- nobody up: the game's own death
end

-- The kill's event action (2026-11-30, owner: "It didn't actually bring me up after my friend revived"). A lycan's
-- kill grab is a paired event action on our player (app.EventActionController: owner "ch1300g54_00_EventPlayerWork",
-- target pl1000) that ends in the game over we refuse; refused, the action never ends: bot A in third person, got up
-- with 350 health, stood on clip 0 with its root motion off and didn't move with the game's Walk input. The game's own
-- EventActionController.endForceActiveTask() ended it and A walked again. So the action active when we go down is
-- noted, and ended (on the game's update) when we get up, if it is still the active one.
-- The grab itself is ended first (2026-12-15): with only our half ended, the lycan that had killed us stayed frozen in
-- the grab for good, its layer driven by the event, and no enemy could grab us again (bot test; nothing freed it after).
-- app.GrappleEventController.forceEndGrapple ends both halves; ours is still looked at GRAB_END_WAIT later.
local GRAB_END_WAIT = 0.5
local function event_actions()
    local go = player()
    local comps = go and safe(go.call, go, "get_Components")
    for _, c in ipairs(comps and safe(coop8_elements, comps) or {}) do
        local td = safe(c.get_type_definition, c)
        if td and td:get_full_name() == "app.EventActionController" then return c end
    end
    return nil
end
local function active_action()                -- the active event action's owner object's name, or nil
    local eac = event_actions()
    if not eac or safe(eac.call, eac, "isActive") ~= true then return nil end
    local o = safe(eac.call, eac, "activeOwnerObj")
    return (o and safe(o.call, o, "get_Name")) or "?"
end
coop8_revive_active_action = active_action    -- (for the tests)
-- A killing grab can drag its victim into the floor: Rose's mannequins pull her 2.4 m down, for a game over that doesn't come here. She sat
-- under the floor, hardly to be reached, and would have been got up there (bots 2026-12-30). So: down where she last stood on her own feet
-- (R.stand), and that grab ended at once. p: where we are now, stand: where we last stood   -> stand, or nil: not dragged down. Pure.
local SUNK, SUNK_NEAR = 0.6, 3.0
function coop8_revive_sunk(p, stand)
    if not p or not stand or stand.y - p.y <= SUNK then return nil end
    return (stand.x - p.x) ^ 2 + (stand.z - p.z) ^ 2 < SUNK_NEAR ^ 2 and stand or nil
end
local function played(go)                     -- an event plays our body
    local mo = go and safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
    local l = mo and safe(mo.call, mo, "getLayer", 0)
    return l ~= nil and safe(l.call, l, "get_Jacked") == true
end
local function stand_look(now)
    if R.stand_t and now >= R.stand_t and now - R.stand_t < 0.25 then return end
    R.stand_t = now
    local go = player()
    if not go or played(go) or coop8_event_running ~= nil and coop8_event_running(now) == true then return end
    local p = safe(function() return go:call("get_Transform"):call("get_Position") end)
    if p then R.stand = { x = p.x, y = p.y, z = p.z } end
end
local function go_down(now)
    if R.downed then return end
    R.downed, R.down_t, R.near_t, R.up_seen, R.party = true, now, nil, now, nil
    R.frame_t, R.held, R.said_t = nil, nil, nil
    R.down_action = active_action()
    local go, _, mech = body()
    if mech then coop8_mech_guns(false) end
    local p = go and safe(function() return go:call("get_Transform"):call("get_Position") end)
    R.pos = p and Vector3f.new(p.x, p.y, p.z) or nil
    local to = not mech and (R.down_action or played(go)) and coop8_revive_sunk(p, R.stand) or nil
    R.sunk = to ~= nil
    if to then
        log(string.format("dragged %.1f m into the floor: down where we stood", to.y - p.y))
        R.pos = Vector3f.new(to.x, to.y, to.z)
        R.end_action, R.end_action_t, R.down_action = R.down_action or "?", nil, nil
    end
    R.downs = R.downs + 1
    send("down")
    note("You're down - your friend has to reach you")
end
local function get_up(why)
    R.downed, R.near_t = false, nil
    R.end_action, R.down_action = R.down_action, nil        -- ended on the game's update (below)
    local _, dc, mech = body()
    local mx = dc and safe(dc.call, dc, "get_maxHealth") or 1000
    if dc then pcall(dc.call, dc, "setHealth(System.Single, System.Single)", mx * REVIVE_HEALTH, mx + 0.0) end
    if mech then coop8_mech_guns(true) end
    R.ups = R.ups + 1
    pcall(clear_game_over_flag)
    send("up")
    note(why)
end
-- Is another blow needed (looked at each second): a mech stays on 1 at its first fatal hit. Pure.
function coop8_revive_kill_again(dead, since) return dead ~= true and since > 1.0 end
-- And a real death the game doesn't let happen: in Rose's last fight our own blow leaves her at 1 health (bots 2026-12-23). Then its game
-- over is asked for, once. Pure.
function coop8_revive_ask_over(dead, since, asked) return dead ~= true and asked ~= true and since > 3.0 end
-- Both are for the body that was to die: it died, is gone (a load) or is another one (after a Restart) - nothing more is asked for. Without
-- this the first frame after Restart, alive and long past the 3 s, got a second game over (review 2026-12-24). Pure.
function coop8_revive_death_over(dead, body_now, body_then) return dead == true or body_now == nil or body_now ~= body_then end
-- It didn't come after all: the revive is on again after 10 s. Not under the game over screen: in Rose's last fight she isn't dead on it, and
-- whoever waits there longer isn't back in the fight (review 2026-12-24). same: still the body that was to die. Pure.
function coop8_revive_rearm(dead, since, over, same) return dead ~= true and since > 10 and not (over == true and same == true) end
local function die_for_real(why, now)
    R.downed, R.allow_death, R.allow_t, R.blow_t, R.asked = false, true, now, now, false
    log("real death: " .. why)
    local go, dc = body()
    R.blow_at = go and safe(go.get_address, go)
    if go and dc then
        local mx = safe(dc.call, dc, "get_maxHealth") or 1000
        pcall(dc.call, dc, "setHealth(System.Single, System.Single)", 1.0, mx + 0.0)
        pcall(dc.call, dc, "addManualDamage(via.GameObject, System.Single)", go, 100000.0)
    end
    send("gameover")
end

-- Stop the death, for our player's controller only (canDie is asked for every character).
if not coop8_revive_hooked then
    coop8_revive_hooked = true
    local m = sdk.find_type_definition("app.DamageController"):get_method("canDie")
    if m then
        local mine = false
        sdk.hook(m, function(args)
            mine = false
            pcall(function()
                local h = coop8_revive_on_can_die
                if h then mine = h(args) end
            end)
        end, function(ret)
            local w = mine
            mine = false
            if w == "mech" then return coop8_revive_mech_dies and coop8_revive_mech_dies(ret) or ret end
            if w == true then return sdk.to_ptr(0) end
            return ret
        end)
    end
    log("hook on DamageController.canDie: " .. tostring(m ~= nil))
    -- A scripted kill (the roller trap in the village: game over on 900/1000 health, bots 2026-11-27) doesn't ask
    -- canDie: it calls app.GameOverManager.requestGameOver() (no arguments, returns nothing). With a friend up it
    -- is refused and we go down instead.
end
if not coop8_revive_hooked_go then
    coop8_revive_hooked_go = true
    local gm = sdk.find_type_definition("app.GameOverManager")
    local rg = gm and gm:get_method("requestGameOver")
    if rg then
        sdk.hook(rg, function(args)
            local refuse = false
            pcall(function()
                local h = coop8_revive_on_game_over
                if h then refuse = h() == true end
            end)
            if refuse then return sdk.PreHookResult.SKIP_ORIGINAL end
        end, function(r) return r end)
    end
    log("hook on GameOverManager.requestGameOver: " .. tostring(rg ~= nil))
end
-- In The Mercenaries canDie is never called for the player (bots, 2026-12-22: health 0, "dead" and the run's clock stopped, and only
-- 3.6 s later the game over that we refuse): app.DamageController.adjustHealth has it built in, and asks checkEvaluationList with the
-- player's own "can die" list. Told no there, the game leaves the player on 1 health by itself.
if not coop8_revive_hooked_eval then
    coop8_revive_hooked_eval = true
    local m = sdk.find_type_definition("app.DamageController"):get_method("checkEvaluationList")
    if m then
        local mine = false
        sdk.hook(m, function(args)
            mine = false
            pcall(function()
                local h = coop8_revive_on_evaluate
                if h then mine = h(args) end
            end)
        end, function(ret)
            local w = mine
            mine = false
            if w == "mech" then return coop8_revive_mech_dies and coop8_revive_mech_dies(ret) or ret end
            if w == true then return sdk.to_ptr(0) end
            return ret
        end)
    end
    log("hook on DamageController.checkEvaluationList: " .. tostring(m ~= nil))
end
-- Our mech is asked about as well. The game leaves it on 1 health the first time by itself (and says so in its answer), so only a "yes, it
-- dies" is ours to change. -> the answer to give instead, or nil
local function is_mech(args)
    local m = coop8_mech_own and coop8_mech_own() or nil
    return m ~= nil and sdk.to_int64(args[2]) == m.dc:get_address() and m or nil
end
coop8_revive_mech_dies = function(ret)
    local ok, r = pcall(function()
        if (sdk.to_int64(ret) & 1) == 0 then return nil end
        local now = os.clock()
        if not should_go_down(now) then return nil end
        go_down(now)
        return sdk.to_ptr(0)
    end)
    return ok and r or nil
end
coop8_revive_on_evaluate = function(args)
    local m = is_mech(args)
    if m then
        local list = safe(m.dc.get_field, m.dc, "CanDieEvaluatorList")
        return list ~= nil and sdk.to_int64(args[4]) == list:get_address() and "mech" or false
    end
    if not mercs() then return false end
    local dc = player_dc()
    if not dc or sdk.to_int64(args[2]) ~= dc:get_address() then return false end
    local list = safe(dc.get_field, dc, "CanDieEvaluatorList")
    if not list or sdk.to_int64(args[4]) ~= list:get_address() then return false end
    local now = os.clock()
    if not should_go_down(now) then return false end
    go_down(now)
    return true
end
-- For coop8_mercs.lua: up again without a friend next to us (the area is finished, and we go along), and a new run (nobody of the
-- last one is down or dead any more)
function coop8_revive_raise(why) if R.downed then get_up(why) return true end return false end
function coop8_revive_fresh()
    if R.downed then get_up("A new run") end
    R.allow_death, R.death_told = false, nil
    each_friend(function() R.friend_down, R.friend_dead_t = false, -1000 end)
end
-- Rose's last boss (coop8_enemies_finale_side): her last attack is answered in time or lost, and it comes only once. The game over that
-- follows is a real one, for everybody (they start again together, as one player does); refused, our player was got up again before a boss
-- that did nothing any more (bots 2026-12-23).
--   whose: "ours" / "theirs" / nil, missed: our player didn't answer it, told: the friend's word that they died for real   -> "die" or nil
function coop8_revive_final(whose, missed, told)
    if whose == "ours" and missed or whose == "theirs" and told then return "die" end
    return nil
end
-- told by friend `from` (nil: the only one): is it the one whose finale it is (slot `owner`)? Pure.
function coop8_revive_final_told(from, owner) return owner ~= nil and (from or 1) == owner end
local function finale() if coop8_enemies and coop8_enemies.finale_now then return coop8_enemies.finale_now() end return nil, false end
coop8_revive_on_game_over = function()
    local now = os.clock()
    local whose, missed = finale()
    if not coop8_revive_off and coop8_revive_final(whose, missed, false) and not R.allow_death then
        R.downed, R.allow_death, R.allow_t, R.blow_t, R.asked = false, true, now, now, true
        log("her last attack wasn't answered: a real game over")
        send("gameover")
        return false
    end
    if not should_go_down(now) then return false end
    R.gameover_refused = (R.gameover_refused or 0) + 1
    go_down(now)
    return true
end
-- (the hook is installed once per game run; what it does can be reloaded)
coop8_revive_on_can_die = function(args)
    if is_mech(args) then return "mech" end
    local dc = player_dc()
    if not dc or sdk.to_int64(args[2]) ~= dc:get_address() then return false end
    local now = os.clock()
    if not should_go_down(now) then return false end
    go_down(now)
    return true
end

coop8_event_handlers = coop8_event_handlers or {}
coop8_event_handlers[#coop8_event_handlers + 1] = function(text, from)
    if coop8_revive_gen ~= GEN then return end
    local now = os.clock()
    if text == "down" then
        local known = R.friend_down
        R.friend_down, R.friend_down_t = true, now
        if not known then note("Your friend is down - stand next to them to get them up") end      -- (told again now and then: see frame)
        if R.downed and not friend_up(now) then die_for_real("both down", now) end
    elseif text == "up" then
        R.friend_down = false
    elseif text == "gameover" then
        R.friend_down, R.friend_dead_t = false, now
        if R.downed and not friend_up(now) then die_for_real("the friend died for real", now)
        elseif not coop8_revive_off and not R.allow_death then
            local whose, _, owner = finale()
            if coop8_revive_final(whose, false, coop8_revive_final_told(from, owner)) then die_for_real("the finale is lost", now) end
        end
    else
        -- where the friend is (see coop8_revive_friend_can_come)
        local to = text:match("^chapter %S+ (%S+)$") or text:match("^chapternow (%S+)$")
            or text:match("^joinbehind (%S+)$") or text:match("^joinahead (%S+)$")
        if to then R.friend_ch = to return end
        if text == "joindone" then R.friend_ch = nil return end     -- (the joiner is in the host's chapter now)
        local hp = text:match("^hp (%d[%d%.]*)$")
        if hp then R.friend_hp, R.friend_hp_t = math.max(0, math.min(1, tonumber(hp) or 0)), now end
    end
end

-- Health for the friend marker (v0.5, 2026-11-30): our health as a share of the most (0..1, two decimals), sent as
-- "hp <share>" when it changes by HP_STEP or more (looked at every HP_EVERY s) and again every HP_AGAIN s, and in the
-- re-sync; the friend's is kept in R.friend_hp / R.friend_hp_t (coop8_marker.lua draws it under their name and drops
-- it when none came for 20 s). A game before v0.5 ignores the line.
local HP_EVERY, HP_STEP, HP_AGAIN = 0.5, 0.02, 10.0
R.hp_sent, R.hp_sent_t, R.hp_look_t = R.hp_sent, R.hp_sent_t or -100, -100
local function our_health()
    local _, dc = body()
    local mx = dc and safe(dc.call, dc, "get_maxHealth")
    local h = dc and safe(dc.call, dc, "get_health")
    if not (mx and h) or mx <= 0 then return nil end
    return math.floor(math.max(0, math.min(1, h / mx)) * 100 + 0.5) / 100
end
coop8_revive_our_health = our_health          -- (for the tests)
local function share_health(now)
    if now - R.hp_look_t < HP_EVERY and now >= R.hp_look_t then return end
    R.hp_look_t = now
    if not coop8_send_event or not any_friend(friend_sample, now) then return end
    if coop8_in_play and not coop8_in_play() then return end
    local h = our_health()
    if not h then return end
    -- (whole percents: 0.57 - 0.55 came out under 0.02 as floats, review 2026-11-30)
    local pct, sent = math.floor(h * 100 + 0.5), R.hp_sent and math.floor(R.hp_sent * 100 + 0.5) or nil
    local changed = sent == nil or math.abs(pct - sent) >= HP_STEP * 100 or (pct ~= sent and (pct == 0 or pct == 100))
    if not changed and now - R.hp_sent_t < HP_AGAIN then return end
    R.hp_sent, R.hp_sent_t = h, now
    coop8_send_event(string.format("hp %.2f", h), true)            -- (quiet: not one log line per change)
end
coop8_resync_providers = coop8_resync_providers or {}
coop8_resync_providers[#coop8_resync_providers + 1] = function()
    if coop8_revive_gen ~= GEN then return nil end
    local h = our_health()
    return h and { string.format("hp %.2f", h) } or nil
end
if coop8_resync_personal then coop8_resync_personal[coop8_resync_providers[#coop8_resync_providers]] = true end

-- Our player is gone while we're down (a load, a chapter change): not down any more, and the friend is told, or
-- their game keeps us down for good (2026-12-01 suite: bot A loaded a save while down and said nothing).
local function player_gone()
    if not R.downed then return end
    R.downed, R.near_t = false, nil
    send("up")
    log("our player is gone while down (a load): up again, the friend told")
end
coop8_revive_player_gone = player_gone        -- (for the tests)
local function tell_death(now)
    -- (the friend's chapter is forgotten 30 s after their body went: the next friend tells theirs in the re-sync)
    each_friend(function()
        if friend_sample(now) then R.no_friend_t = nil
        else
            R.no_friend_t = R.no_friend_t or now
            if now - R.no_friend_t > 30 then R.friend_ch = nil end
        end
    end)
    local _, dc = body()
    local dead = dc ~= nil and safe(dc.call, dc, "get_isDead") == true
    local act = coop8_revive_tell_death(dead, R.death_told == true, R.allow_death, R.downed)
    if act == "tell" then
        R.death_told = true
        if any_friend(friend_sample, now) then send("gameover") end
    elseif act == "rearm" then R.death_told = nil end
end
local function frame(now)
    tell_death(now)
    if R.allow_death then
        -- the real death is under way; re-arm once the player is alive again (retry / load)
        local go, dc, mech = body()
        local dead = dc ~= nil and safe(dc.call, dc, "get_isDead") == true
        if coop8_revive_death_over(dead, dc and go and safe(go.get_address, go), R.blow_at) then R.asked, R.blow_t = true, nil end
        if mech and go and dc and R.blow_t and coop8_revive_kill_again(dead, now - R.blow_t) then
            R.blow_t = now
            pcall(dc.call, dc, "addManualDamage(via.GameObject, System.Single)", go, 100000.0)
        end
        if dc and coop8_revive_ask_over(dead, now - (R.allow_t or now), R.asked) then
            R.asked = true
            local gm = sdk.get_managed_singleton("app.GameOverManager")
            log("still alive: the game over is asked for: " .. tostring(gm ~= nil and pcall(gm.call, gm, "requestGameOver")))
        end
        local st = player_status()
        if dc and coop8_revive_rearm(dead, now - (R.allow_t or now), st ~= nil and safe(st.call, st, "get_isGameOver") == true,
            go ~= nil and safe(go.get_address, go) == R.blow_at) then
            R.allow_death, R.blow_t = false, nil
            if mech then coop8_mech_guns(true) end      -- (it lives on: never with its guns off)
        end
        return
    end
    if not R.downed then stand_look(now) return end
    -- A refused game over leaves app.PlayerStatus.isGameOver true (bots, 2026-11-27: that game then never made
    -- its next chapter change). Put back to false while down and when getting up.
    clear_game_over_flag()
    local go, dc, mech = body()
    if not go or not dc then player_gone() return end          -- the player is gone (a load): not down any more
    -- held in place on 1 health
    local mx = safe(dc.call, dc, "get_maxHealth") or 1000
    if (safe(dc.call, dc, "get_health") or 0) ~= 1 then pcall(dc.call, dc, "setHealth(System.Single, System.Single)", 1.0, mx + 0.0) end
    local last = R.frame_t or now
    R.frame_t = now
    local scene = coop8_event_running ~= nil and coop8_event_running(now) == true
    if coop8_revive_down_hold(scene, coop8_in_play == nil or coop8_in_play() == true) then
        if now > last then R.down_t, R.up_seen = R.down_t + (now - last), (R.up_seen or last) + (now - last) end     -- (the limits wait)
        R.near_t, R.held = nil, true
        return
    end
    if R.held then                                  -- out of the scene: down where the scene left us
        R.held = nil
        local p = safe(function() return go:call("get_Transform"):call("get_Position") end)
        if p then p = R.sunk and coop8_revive_sunk(p, R.stand) or p R.pos = Vector3f.new(p.x, p.y, p.z) end
    end
    if R.pos then
        -- put back only when moved off the spot: a warp every frame reset the player's motion (the sitting pose
        -- never held: layer 0 went back to clip 4 each frame, bot test 2026-11-28)
        local cur = safe(function() return go:call("get_Transform"):call("get_Position") end)
        local off = cur and ((cur.x - R.pos.x) ^ 2 + (cur.z - R.pos.z) ^ 2 + (R.sunk and (cur.y - R.pos.y) ^ 2 or 0)) or 1
        if off > 0.25 * 0.25 then
            local mc = safe(go.call, go, "getComponent(System.Type)", sdk.typeof("app.MoveController"))
            local rot = safe(function() return go:call("get_Transform"):call("get_Rotation") end)
            if mc and rot then pcall(mc.call, mc, "warp(via.vec3, via.Quaternion)", R.pos, rot) end
        end
    end
    -- (R.no_revive: test switch, off by default)
    local near = R.pos and not R.no_revive and any_friend(function()
        local s = one_up(now) and friend_sample(now) or nil
        if not s then return false end
        local dx, dy, dz = s.px - R.pos.x, s.py - R.pos.y, s.pz - R.pos.z
        return dx * dx + dy * dy + dz * dz <= coop8_revive_reach(mech ~= nil) ^ 2
    end)
    if near then
        R.near_t = R.near_t or now
        if now - R.near_t >= REVIVE_TIME then get_up("Your friend got you up") return end
    else R.near_t = nil end
    -- (a party of 3-4: the one who could have come may leave, with others down here too; review 2026-12-22)
    if coop8_many_friends ~= nil and coop8_many_friends() then R.party = true end
    R.up_seen = coop8_revive_up_seen(R.party, R.party and friend_up(now), R.up_seen, now)
    -- (with no limit here the friend's games hear it again, or they'd take it for a lost message: drop_stale_friend_down)
    if mercs() and now - (R.said_t or R.down_t) > 20 then R.said_t = now send("down") end
    local over = coop8_revive_give_up(now - R.down_t, math.max(all_gone_for(now), now - R.up_seen), mercs())
    if over then die_for_real(over, now) end
end

-- Down pose (2026-11-28; owner: "in re7 ethan was sitting when he went down"). The player's banks have no plain
-- sitting clip; Ethan's own fall (bank 0 "Hands" clip 800, Damage_132_Fall_Down) is played, then clip 305
-- (General_046_Supine_to_Crouch: up from lying on the back) held still on frame R.sit_frame (3), sitting on the
-- ground. Used for the downed player in their own game (they were only held in place, standing) and for their
-- body in the friend's game. The body's leg clip lasts 3 s unless asked again, so it is asked every second.
local DOWN_FALL, DOWN_SIT, FALL_S = 800, 305, 2.4
R.sit_frame = R.sit_frame or 3         -- the held frame of clip 305: sitting back on the hands, legs out (tested 2026-11-28)
local DOWN_LOOP = DOWN_SIT
local function friend_pose(now)
    if not coop8_ghost_legs then return end
    if R.friend_down and not (coop8_mech and coop8_mech.F and coop8_mech.F.on) then        -- (down in a mech: they stay seated)
        if not R.fpose_t then R.fpose_t, R.fpose = now, DOWN_FALL end
        if R.fpose == DOWN_FALL and now - R.fpose_t > FALL_S then R.fpose = DOWN_LOOP end
        if now - (R.fpose_ask or 0) > 1.0 then
            R.fpose_ask = now
            coop8_ghost_legs(R.fpose, 0, R.fpose == DOWN_SIT and R.sit_frame or nil)
        end
    elseif R.fpose_t then
        R.fpose_t, R.fpose, R.fpose_ask = nil, nil, nil
        coop8_ghost_legs(nil)            -- back to walking with the friend's own movement
    end
end

-- Our own body while down: the fall, then sitting (the same clips), on layer 0 of our player's Motion; the game
-- gets its legs back when we are up.
local change_m = nil
for _, m in ipairs(sdk.find_type_definition("via.motion.TreeLayer"):get_methods()) do
    if m:get_name() == "changeMotion" and #(m:get_param_types() or {}) == 6 then change_m = m end
end
-- (Checked 2026-11-28 with a camera from the side: held this way the downed player sits on the ground in their own
-- game; with the normal camera the sitting body drops below the frame, which first looked like "still standing".)
-- R.own_down_pose = false switches it off.
if R.own_down_pose == nil then R.own_down_pose = true end
local function own_pose(now)
    if not R.own_down_pose then return end
    local go = player()
    local mo = go and safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
    local l = mo and safe(mo.call, mo, "getLayer", 0)
    if not l or not change_m then return end
    if R.downed and (R.held or coop8_mech_own and coop8_mech_own()) then return end          -- (a scene drives our body: see frame; or we sit in the mech)
    if R.downed then
        R.own_t = R.own_t or now
        local clip, hold = DOWN_FALL, nil
        if now - R.own_t > FALL_S then clip, hold = DOWN_SIT, R.sit_frame end
        if safe(l.call, l, "get_MotionID") ~= clip then pcall(change_m.call, change_m, l, 0, clip, (hold or 0) + 0.0, 4.0, 2, 0) end
        if hold then
            safe(l.call, l, "set_Frame", hold + 0.0) safe(l.call, l, "set_Speed", 0.0)
        end
    elseif R.own_t then
        R.own_t = nil
        -- back to the idle stance (clip 0, the standing tree): the game didn't put it back by itself, the bot stood
        -- frozen on the last frame of the sitting clip after getting up (2026-11-28)
        pcall(change_m.call, change_m, l, 0, 0, 0.0, 10.0, 2, 0)
        safe(l.call, l, "set_Speed", 1.0)
    end
end

-- the kill's event action ended once we're up (see event_actions above): only the one noted when we went down
re.on_pre_application_entry("UpdateBehavior", function()
    if coop8_revive_gen ~= GEN or not R.end_action then return end
    local want, now = R.end_action, os.clock()
    if not R.end_action_t then                       -- first the grab, both halves
        local ok, ended = pcall(function() return coop8_enemies_end_grab ~= nil and coop8_enemies_end_grab(nil) end)
        R.end_action_t = now
        if ok and ended then log("up: the grab that took us down ended") R.end_action_t = now + GRAB_END_WAIT end
    end
    if now < R.end_action_t then return end
    R.end_action, R.end_action_t = nil, nil
    pcall(function()
        local now_active = active_action()
        if now_active == nil then return end
        if now_active ~= want then log("up: the event action now (" .. now_active .. ") isn't the kill's (" .. want .. "): left alone") return end
        local eac = event_actions()
        local ok = eac ~= nil and pcall(eac.call, eac, "endForceActiveTask")
        log("up: the kill's event action ended (" .. want .. "), ok=" .. tostring(ok))
    end)
end)

re.on_frame(function()
    if coop8_revive_gen ~= GEN then return end
    local now = os.clock()
    each_friend(function() pcall(drop_stale_friend_down, now) end)
    local okp, errp = pcall(own_pose, now)
    if not okp then log("own pose error: " .. tostring(errp)) end
    local ok, err = pcall(frame, now)
    if not ok then log("frame error: " .. tostring(err)) end
    ok, err = pcall(each_friend, friend_pose, now)
    if not ok then log("friend pose error: " .. tostring(err)) end
    ok, err = pcall(share_health, now)
    if not ok and now - (R.hp_err_t or -100) > 10 then R.hp_err_t = now log("health share error: " .. tostring(err)) end
    -- on-screen words
    pcall(function()
        local text = nil
        if R.downed then
            local left = math.max(0, DOWN_LIMIT - (now - R.down_t))
            text = R.near_t and string.format("Your friend is getting you up... %.0f", math.max(0, REVIVE_TIME - (now - R.near_t)))
                or mercs() and "You're down - your friend has to reach you"
                or string.format("You're down - your friend has to reach you (%.0f s)", left)
        elseif any_friend(function() return R.friend_down end) then text = "Your friend is down - stand next to them to get them up"
        elseif now - R.msg_t < 4 then text = R.msg end
        if coop8_ui_messages == false and not R.downed then text = nil end   -- co-op menu switch (being down is always shown)
        if text and draw and draw.text then draw.text(text, 60, 120, R.downed and 0xFF4040FF or 0xFFFFFFFF) end
    end)
end)
log("loaded (generation " .. GEN .. ")")
