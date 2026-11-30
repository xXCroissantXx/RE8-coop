-- coop8_enemies.lua: village-coop, shared enemies. Design from Molded Together's coop_enemies.lua (RE7): an enemy
-- that loses health or dies in one player's game does so in the other's, and each enemy is run by one game and
-- followed by the other.
-- RE8 facts (NOTES.md, 2026-11-27):
--   * Every enemy, animal and NPC comes out of an app.Spawn.EnemySpawnInfo component (138 in the village chapter).
--     Its folder name plus its object name ("c02_1_NpcSet_06/em1110_SpawnInfo_NpcSet_06") is saved in the level, so
--     it is the same on both PCs: that is the enemy's id. get_spawnInstance() is the live enemy (or nil); enemies
--     waiting in the pool sit at y = -100.
--   * The live enemy carries app.EnemyUpdater; get_damageController() is an app.DamageController with get_health,
--     get_maxHealth, get_isDead, setHealth(Single, Single) and addManualDamage(GameObject, Single) (which lands on
--     the enemy's next update; the amount must be a float).
-- Events (coop8_ghost.lua's reliable channel):
--   ehp <id> <health>     the enemy's health went down to this
--   ekill <id>            it died
-- Snapshot lines (coop8_ghost.lua's unreliable stream, 15 a second), from the game that runs the enemy:
--   e <id> <x> <y> <z> <qx> <qy> <qz> <qw> <bank> <motion> <frame> <speed> <distance to that game's player>
--
-- SAFETY RULE (2026-11-27, three frozen games): never call anything on an enemy the game may have destroyed. The
-- story destroys enemies between two frames (a "KillOperation" on a story step); a call on a destroyed GameObject
-- throws inside the game (System.InvalidOperationException in the log) and the game locked up seconds later. So
-- every frame, before anything else, the list of spawn points is read from the scene again and every enemy we know
-- is checked against it by address (validate); nothing below touches an enemy that was not confirmed this frame.

local GEN = (coop8_enemies_gen or 0) + 1
if coop8_enemies_release_all then pcall(coop8_enemies_release_all) end     -- a reload: puppets get their AI back first
coop8_enemies_gen = GEN
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local ref_log = log
local function log(msg) if ref_log then pcall(ref_log.info, "[coop8_enemies] " .. tostring(msg)) end end

local POLL_EVERY = 0.1      -- s between health checks of the live enemies
local HP_SEND_EVERY = 0.2   -- s: at most this often per enemy
local APPLY_GUARD = 2.0     -- s: a change we made on the friend's word isn't sent back
local OWN_MARGIN = 1.5      -- m: the friend must be this much nearer before an enemy changes hands
local PUPPET_TIMEOUT = 2.0  -- s without a line from the friend: the puppet gets its AI back
local POS_TAU, ROT_TAU = 0.08, 0.10       -- s: how fast a puppet closes on the newest line
local SNAP_DIST = 4.0       -- m: further off than this, it is put there at once
-- Handovers (2026-11-29, playtest: control of each lycan flipped every few s between two players at similar
-- distances, and every flip snapped it to the other game's spot - rubberbanding):
--   a following game takes an enemy back only when its player is RELEASE_MARGIN m nearer for RELEASE_HOLD s;
--   for HANDOVER_S s after a game starts following, the enemy glides (HANDOVER_TAU) instead of snapping, unless it
--   is further off than HANDOVER_SNAP.
local RELEASE_MARGIN, RELEASE_HOLD = 6.0, 1.5
local HANDOVER_S, HANDOVER_TAU, HANDOVER_SNAP = 0.8, 0.30, 12.0
function coop8_enemies_take_back(d_me, d_friend, nearer_since, now)
    if d_me + RELEASE_MARGIN >= d_friend then return false, nil end
    if not nearer_since then return false, now end
    if now - nearer_since >= RELEASE_HOLD then return true, nil end
    return false, nearer_since
end
local POOL_Y = -90          -- enemies waiting in the pool sit at y = -100

coop8_enemies = { tracked = {}, puppets = {}, pending_kill = {}, sent = 0, applied = 0,
    move = { sent = 0, recv = 0, taken = 0, released = 0 } }
local E = coop8_enemies

-- Never run from the friend's game (2026-11-30, the owner's castle save: bot A's game took its Duke over from B's, his
-- AI off and moved by the other game): the Duke (em4070: him and his carriage). His shop is each player's own, so his
-- AI and his talk belong to the game whose player stands at his counter. He still comes out in both games (espawn).
local OWN_ONLY = { "/em4070_" }
local function puppetable(id)
    for _, p in ipairs(OWN_ONLY) do if id:find(p, 1, true) then return false end end
    return true
end
coop8_enemies_puppetable = puppetable         -- (for the tests)

-- Host for ties (2026-11-27, owner: "one glitched through the wall and was able to hit the second bot through the
-- wall"). An enemy is run by the game whose player is nearer by OWN_MARGIN; with the two players side by side
-- neither was, so BOTH games ran the enemy with its own AI, the two copies drifted apart, and when one game took it
-- over later its copy jumped across the gap, through walls. Now a tie goes to the host: each game draws a number
-- once (kept over script reloads), they swap it ("erank"), the lower one is the host. A tie never leaves an
-- enemy run in both games.
if not coop8_enemy_rank then
    math.randomseed(os.time() + math.floor((os.clock() % 1000) * 1000000))
    coop8_enemy_rank = math.random(1, 1073741823)
end
E.friend_rank = nil
local function is_host()
    -- the session's host (coop8_join.lua) leads ties too, so one game leads both the objectives and the enemies
    local role = coop8_join_role and coop8_join_role()
    if role == "host" then return true elseif role == "guest" or role == "joiner" then return false end
    if not E.friend_rank then return true end
    if E.friend_rank == coop8_enemy_rank then return false end     -- (equal: both wait for a redraw; never both host)
    return coop8_enemy_rank < E.friend_rank
end
coop8_enemies_is_host = is_host

local function find_all(tn)
    local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    local arr = safe(function() return scene:call("findComponents(System.Type)", sdk.typeof(tn)) end)
    return arr and safe(arr.get_elements, arr) or nil
end
local function player()
    local p = sdk.get_managed_singleton("app.PropsManager")
    return p and safe(p.get_field, p, "<Player>k__BackingField")
end
local function addr(o) return o and safe(o.get_address, o) or nil end
local function pos_of(go) return safe(function() return go:call("get_Transform"):call("get_Position") end) end
local function dist(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2) end

local function id_of(info)
    local go = safe(info.call, info, "get_GameObject")
    local name = go and safe(go.call, go, "get_Name")
    local f = go and safe(go.call, go, "get_Folder")
    local fname = f and safe(f.call, f, "get_Name")
    if not name then return nil end
    return (tostring(fname or "?") .. "/" .. tostring(name)):gsub("%s", "_")
end

-- Validation --------------------------------------------------------------------------------------------------
local info_ids = {}         -- spawn point address -> id (ids are read once per spawn point, re-read every 5 s)
local ids_t = -100
local valid_t = -1          -- os.clock() of the last validation; E.ok is false when the scene couldn't be read
E.ok = false
local kill_here

local function drop(id, why)
    local pp = E.puppets[id]
    if pp then E.puppets[id] = nil E.move.released = E.move.released + 1 end   -- its objects are gone: nothing to hand back
    E.tracked[id] = nil
end

local not_ready = {}        -- enemy address -> when we last found it not set up
local function validate(now)
    if now - valid_t < 0.002 then return E.ok end      -- already done this frame
    valid_t = now
    E.ok = false
    local list = find_all("app.Spawn.EnemySpawnInfo")
    if not list then return false end                  -- unreadable this frame: touch nothing
    local refresh = now - ids_t > 5
    if refresh then ids_t = now info_ids = {} not_ready = {} end
    local seen_ids, live = {}, {}
    for _, info in ipairs(list) do
        local a = addr(info)
        if a then
            local id = info_ids[a]
            if not id then
                id = id_of(info)
                if id then
                    if seen_ids[id] then id = id .. "#" .. seen_ids[id] end
                    info_ids[a] = id
                end
            end
            if id then
                seen_ids[id] = (seen_ids[id] or 1) + 1
                local inst = safe(info.call, info, "get_spawnInstance")
                live[id] = { info = info, inst = inst, inst_addr = addr(inst) }
            end
        end
    end
    for id, e in pairs(E.tracked) do
        local l = live[id]
        if not l or not l.inst or l.inst_addr ~= e.addr then drop(id, "gone") end
    end
    for id, l in pairs(live) do
        if l.inst and not E.tracked[id] and now - (not_ready[l.inst_addr] or -100) > 1.0 then
            -- An enemy that isn't set up yet (title screen, loading) throws on get_damageController (1674 game
            -- exceptions in one start, 2026-11-27): ask get_hasReferences first, and look again a second later.
            local up = safe(l.inst.call, l.inst, "getComponent(System.Type)", sdk.typeof("app.EnemyUpdater"))
            local ready = up and safe(up.call, up, "get_hasReferences") == true
            local dc = ready and safe(up.call, up, "get_damageController")
            if not dc then not_ready[l.inst_addr] = now end
            if dc then
                local e = { id = id, info = l.info, go = l.inst, addr = l.inst_addr, up = up, dc = dc, hp = safe(dc.call, dc, "get_health"),
                    dead = safe(dc.call, dc, "get_isDead") == true, sent_t = 0 }
                E.tracked[id] = e
                if E.pending_kill[id] and not e.dead then
                    E.pending_kill[id] = nil
                    E.ok = true
                    kill_here(e, "the friend killed it before it appeared here")
                end
            end
        elseif l.inst and E.tracked[id] then
            E.tracked[id].go, E.tracked[id].info = l.inst, l.info      -- fresh handles to the same objects
        end
    end
    E.live = live          -- this frame's spawn points: id -> { info, inst }
    E.ok = true
    return true
end

-- Who is out (2026-11-27) -------------------------------------------------------------------------------------
-- Enemies, animals and villagers are brought out by small story trees, many of them on a trigger zone that only
-- the player who walked there fires. In Luiza's house the villagers were out in one bot's game and never in the
-- other's, so the friend's cutscenes had people and props missing (owner's report; bots: em4103 / em4104 / em4105
-- "awake" in A only). When a spawn point brings its enemy out in one game, the other game asks its own spawn point
-- for the same, with the game's own call: SpawnInfo.requestSpawn(SpawnStateName.Spawn, nil) (traced: the game
-- itself passes a state value and no requester).
--   espawn <id>
E.spawned = E.spawned or {}
E.pending_spawn = E.pending_spawn or {}
E.spawn_applying = E.spawn_applying or {}
E.spawn_retry = E.spawn_retry or {}
-- (2026-11-28) Why a request is refused: enemies come from a fixed pool per kind (app.SpawnInstancePool, e.g.
-- "em1240Pool" = 8 lycans). An enemy the story ends while it is still awake is only put back in the pool once the
-- player is far away (bot B: 4 barn lycans finished by the story kept 4 of the 8 slots, hidden but updating, until
-- B's player was moved 90 m off; then all 4 went back). Until then the next wave's requests are refused
-- (get_isLatestRequestFaild). So the request is repeated every 4 s for 2 minutes, and given up once the friend's
-- game has finished that enemy.
local SPAWN_RETRY_GAP, SPAWN_RETRIES = 4, 30
E.presence = E.presence or { sent = 0, applied = 0 }
local SPAWN_STATE = nil
local function spawn_state()
    if SPAWN_STATE == nil then
        local td = sdk.find_type_definition("app.Spawn.SpawnStateName")
        local f = td and td:get_field("Spawn")
        SPAWN_STATE = f and safe(f.get_data, f, nil) or false
    end
    return SPAWN_STATE
end
local function spawn_here(id, l, why)
    if safe(l.info.call, l.info, "get_isSpawned") == true or safe(l.info.call, l.info, "get_isCompleted") == true then return end
    local st = spawn_state()
    if not st then return end
    E.spawn_applying[id] = os.clock()
    local ok = pcall(l.info.call, l.info, "requestSpawn", st, nil)
    E.presence.applied = E.presence.applied + 1
    -- requestSpawn can return without the enemy coming out (pool full, see SPAWN_RETRIES): looked at again, asked again
    local r = E.spawn_retry[id]
    if not r then E.spawn_retry[id] = { n = 0, t = os.clock() } else r.t = os.clock() end
    log("brought out here (" .. why .. "): " .. id .. " ok=" .. tostring(ok) .. (r and (" (try " .. (r.n + 1) .. ")") or ""))
end
-- A spawn point that finished in one game (its enemy killed, or an event actor whose scene is over) finishes in the
-- other too (2026-11-27: c02_1_IntroductionArea_01/em1240_SpawnInfo_Event_01 "done" in the owner's game, still out
-- and parked at y=-100 in the bot's). Only an enemy that is asleep here is finished this way; an awake one dies
-- through "ekill" (its health), never by being switched off under a player.
--   edone <id>
E.done = E.done or {}
E.pending_done = E.pending_done or {}
local KILL_STATE = nil
local function kill_state()
    if KILL_STATE == nil then
        local td = sdk.find_type_definition("app.Spawn.SpawnStateName")
        local f = td and td:get_field("Kill")
        KILL_STATE = f and safe(f.get_data, f, nil) or false
    end
    return KILL_STATE
end
-- A cutscene's own actors: spawn points named "..._EV_<n>" (c02_1_Barn_Event_03/em1240_EV_00, the hand-bite
-- scene's lycan). Each game's scene brings them out and puts them away itself, so they are never shared as
-- finished: a "finished" from a game that is past the scene removed the lycan from the scene in a game that hadn't
-- played it yet (playtest 2026-11-29). Fights in event folders ("..._SpawnInfo_Event_00") are shared as before.
function coop8_enemies_scene_actor(id)
    local name = tostring(id):match("/([^/]+)$") or tostring(id)
    return name:find("_EV_%d+$") ~= nil
end
-- A "finished" from the friend's game for an enemy that wasn't out here yet is remembered (E.pending_done) and
-- applied when it comes out. But an enemy that comes out DURING a scene here is that scene's actor: removing it
-- emptied the scene (playtest 2026-11-29: the hand-bite scene's lycan, the church scene's big em1060, in the game
-- that was behind). So: "wait" while loading or while a scene runs, "drop" once it came out in a scene, else "apply".
E.out_in_scene = E.out_in_scene or {}
function coop8_enemies_pending_done_action(settled, scene_now, out_in_scene)
    if out_in_scene then return "drop" end
    if not settled or scene_now then return "wait" end
    return "apply"
end
local function done_here(id, l, why)
    if safe(l.info.call, l.info, "get_isCompleted") == true then return true end
    if safe(l.info.call, l.info, "get_isSpawned") ~= true then return false end     -- not out here: wait
    local inst = safe(l.info.call, l.info, "get_spawnInstance")
    local awake = inst ~= nil and safe(inst.call, inst, "get_DrawSelf") == true and safe(inst.call, inst, "get_UpdateSelf") == true
    -- background animals (em30xx: crows, goats, chickens; folders "AnimalSet") are no fight: finished awake too
    local animal = id:find("AnimalSet", 1, true) ~= nil or id:find("/em30%d%d") ~= nil
    if awake and not animal then log("not finished here (" .. why .. "): " .. id .. " is awake here") return true end
    E.spawn_applying[id] = os.clock()
    local ok = pcall(l.info.call, l.info, "requestKill", nil)
    log("finished here (" .. why .. "): " .. id .. " ok=" .. tostring(ok))
    return true
end
local presence_t = 0
local function poll_presence(now)
    if now - presence_t < 0.25 then return end
    presence_t = now
    local first = next(E.spawned) == nil
    local settled = coop8_settled == nil or coop8_settled(now) == true      -- (coop8_story.lua)
    local spawned_one = false
    for id, l in pairs(E.live or {}) do
        local sp = safe(l.info.call, l.info, "get_isSpawned") == true
        local was = E.spawned[id]
        if sp and was == false and not first then
            local ap = E.spawn_applying[id]
            if ap and now - ap < 10 then E.spawn_applying[id] = nil
            elseif coop8_send_event then coop8_send_event("espawn " .. id) E.presence.sent = E.presence.sent + 1 end
        end
        E.spawned[id] = sp
        local dn = safe(l.info.call, l.info, "get_isCompleted") == true
        if dn and E.done[id] == false and not first and not coop8_enemies_scene_actor(id) then
            local ap = E.spawn_applying[id]
            if not (ap and now - ap < 10) and coop8_send_event then coop8_send_event("edone " .. id) E.presence.sent = E.presence.sent + 1 end
        end
        E.done[id] = dn
        -- gone again here: the next time it comes out is judged afresh (review M3, 2026-11-29: once it had come out in
        -- a scene, every later "finished" from the friend for it was dropped for the whole session)
        if not sp and E.out_in_scene[id] then E.out_in_scene[id] = nil end
        local pd = E.pending_done[id]
        if pd then
            local scene_now = coop8_event_running ~= nil and coop8_event_running(now) == true
            if sp and was == false and scene_now then E.out_in_scene[id] = true end
            local act = coop8_enemies_pending_done_action(settled, scene_now, E.out_in_scene[id] == true)
            if act == "drop" then
                E.pending_done[id] = nil
                log("kept here (it came out in a scene here, the scene's own): " .. id)
            elseif act == "apply" then
                -- 10 min: a point that isn't out here yet may come out later (the player walks into its zone)
                if now - pd > 600 or done_here(id, l, "the friend's game finished it before it was out here") then E.pending_done[id] = nil end
            end
        end
        local r = E.spawn_retry[id]
        if r then
            if sp or dn then
                if r.n > 0 then log("came out here after " .. r.n .. " more tries: " .. id) end
                E.spawn_retry[id] = nil
            elseif now - r.t > SPAWN_RETRY_GAP then
                r.n = r.n + 1
                if r.n > SPAWN_RETRIES then
                    -- get_isLatestRequestFaild (the game's spelling) = the game refused the request (bot test
                    -- 2026-11-28: a court lycan asked from script in the walking game itself was refused too)
                    log("never came out here: " .. id .. " (game refused: " .. tostring(safe(l.info.call, l.info, "get_isLatestRequestFaild")) .. ")")
                    E.spawn_retry[id] = nil
                else spawn_here(id, l, "it didn't come out yet") end
            end
        end
        -- the friend's waiting spawns: only once this game has settled, and one per look (0.25 s), never a burst
        local want = E.pending_spawn[id]
        if want and settled and not spawned_one then
            E.pending_spawn[id] = nil
            if now - want < 120 then spawn_here(id, l, "the friend's game brought it out before it was loaded here") spawned_one = true end
        end
    end
    for id in pairs(E.spawned) do if not (E.live or {})[id] then E.spawned[id] = nil E.done[id] = nil end end
end

-- Health and deaths -------------------------------------------------------------------------------------------
kill_here = function(e, why)
    if safe(e.dc.call, e.dc, "get_isDead") then return false end
    e.applying = os.clock()
    local hp = safe(e.dc.call, e.dc, "get_health") or 0
    -- the game's own damage path, from our player, for more than it has left: it dies with its normal reaction
    local ok = pcall(e.dc.call, e.dc, "addManualDamage(via.GameObject, System.Single)", player(), hp + 100000.0)
    log("killed here (" .. why .. "): " .. e.id .. " ok=" .. tostring(ok))
    E.applied = E.applied + 1
    return ok
end

local poll_t = 0
local function poll(now)
    if now - poll_t < POLL_EVERY then return end
    poll_t = now
    for id, e in pairs(E.tracked) do
        local hp = safe(e.dc.call, e.dc, "get_health")
        local dead = safe(e.dc.call, e.dc, "get_isDead") == true
        local ours = not (e.applying and now - e.applying < APPLY_GUARD)
        if e.target and now - e.target_t > 0.5 then
            if hp and not dead and math.abs(hp - e.target) > 0.5 then
                local mx = safe(e.dc.call, e.dc, "get_maxHealth")
                if mx then pcall(e.dc.call, e.dc, "setHealth(System.Single, System.Single)", e.target + 0.0, mx + 0.0) hp = e.target end
            end
            e.hp, e.target = hp, nil
        end
        if dead and not e.dead then
            e.dead = true
            if ours and coop8_send_event then coop8_send_event("ekill " .. id) E.sent = E.sent + 1 end
        elseif hp and e.hp and hp < e.hp - 0.5 and not dead then
            if ours and now - e.sent_t >= HP_SEND_EVERY then
                e.sent_t = now
                e.hp = hp
                if coop8_send_event then coop8_send_event(string.format("ehp %s %.1f", id, hp)) E.sent = E.sent + 1 end
            elseif not ours then e.hp = hp end
        elseif hp and e.hp and hp > e.hp then e.hp = hp       -- healed / reset
        end
    end
end

coop8_resync_providers = coop8_resync_providers or {}
coop8_resync_providers[#coop8_resync_providers + 1] = function()
    if coop8_enemies_gen ~= GEN then return nil end
    -- the SAFETY RULE: the re-sync can come at any moment (a hello, a load), so the enemies are confirmed here first
    -- (review 2026-11-29: it read health from enemies a story step may just have destroyed)
    if not validate(os.clock()) then return { "erank " .. coop8_enemy_rank } end
    local out = { "erank " .. coop8_enemy_rank }
    -- damaged enemies' health too (2026-11-29: damage done before the friend connected stayed missing in their game,
    -- 700 there against 640 here); "ehp" only ever lowers health on the other side
    for id, e in pairs(E.tracked or {}) do
        local hp = not e.dead and e.dc and safe(e.dc.call, e.dc, "get_health")
        local mx = hp and safe(e.dc.call, e.dc, "get_maxHealth")
        if hp and mx and hp < mx - 0.5 and hp > 0 then out[#out + 1] = string.format("ehp %s %.1f", id, hp) end
    end
    for id, l in pairs(E.live or {}) do
        if safe(l.info.call, l.info, "get_isCompleted") == true then
            if not coop8_enemies_scene_actor(id) then out[#out + 1] = "edone " .. id end
        elseif safe(l.info.call, l.info, "get_isSpawned") == true then out[#out + 1] = "espawn " .. id end
    end
    return out
end

coop8_event_handlers = coop8_event_handlers or {}
coop8_event_handlers[#coop8_event_handlers + 1] = function(text)
    if coop8_enemies_gen ~= GEN then return end
    local rk = text:match("^erank (%d+)$")
    if rk then
        local was_host = is_host()
        E.friend_rank = tonumber(rk)
        if E.friend_rank == coop8_enemy_rank then        -- same number (rare): draw again and tell the friend
            coop8_enemy_rank = math.random(1, 1073741823)
            if coop8_send_event then coop8_send_event("erank " .. coop8_enemy_rank) end
        elseif not E.rank_sent_back then                  -- make sure the friend has ours too
            E.rank_sent_back = true
            if coop8_send_event then coop8_send_event("erank " .. coop8_enemy_rank) end
        end
        if was_host ~= is_host() then log("tie host for enemies: " .. (is_host() and "this game" or "the friend's game")) end
        return
    end
    local sid = text:match("^espawn (%S+)$")
    if sid then
        if validate(os.clock()) and E.live and E.live[sid] and (coop8_settled == nil or coop8_settled()) then spawn_here(sid, E.live[sid], "the friend's game brought it out")
        else E.pending_spawn[sid] = os.clock() end
        return
    end
    local did = text:match("^edone (%S+)$")
    if did and coop8_enemies_scene_actor(did) then return end      -- each game's scene runs its own actors
    if did then
        local now = os.clock()
        E.spawn_retry[did] = nil                -- finished in the friend's game: no more asking for it here
        E.friend_done[did] = true
        if not (validate(now) and E.live and E.live[did] and done_here(did, E.live[did], "the friend's game finished it")) then
            E.pending_done[did] = now
        end
        return
    end
    local id = text:match("^ekill (%S+)$")
    local hid, hp = text:match("^ehp (%S+) (-?[%d%.]+)$")
    if not id and not hid then return end
    if not validate(os.clock()) then
        if id then E.pending_kill[id] = true end       -- can't look now: the kill is applied when the enemy is seen
        return
    end
    if id then
        local e = E.tracked[id]
        if e then kill_here(e, "the friend killed it") else E.pending_kill[id] = true log("remembered kill: " .. id) end
        return
    end
    local e = E.tracked[hid]
    hp = tonumber(hp)
    if e and hp and not e.dead then
        local mine, mx = safe(e.dc.call, e.dc, "get_health"), safe(e.dc.call, e.dc, "get_maxHealth")
        if mine and mx and mine > hp + 0.5 then
            e.applying = os.clock()
            e.hp = hp
            -- the game's own damage path (the enemy flinches). It lands on the enemy's next update, not at once
            -- (bot test 2026-11-27), so the exact value is checked half a second later (see poll).
            pcall(e.dc.call, e.dc, "addManualDamage(via.GameObject, System.Single)", player(), (mine - hp) + 0.0)
            e.target, e.target_t = hp, os.clock()
            E.applied = E.applied + 1
        end
    end
end

-- Movement (Molded Together's "host and puppets", per enemy) ---------------------------------------------------
-- The game that runs an enemy (its real AI) sends one snapshot line for it while it is out in the world. The other
-- game makes its copy a puppet: its AI is switched off (requestThinkOff) and it is put where the line says,
-- playing the same clip. Who runs it: the game whose player is nearer (by OWN_MARGIN or more, so it doesn't flip
-- back and forth). Only an enemy that our own game has out in the world is followed, and never while a scene runs
-- here (the scene moves its own actors). A puppet that gets no line for PUPPET_TIMEOUT gets its AI back.
local change_motion
for _, m in ipairs(sdk.find_type_definition("via.motion.TreeLayer"):get_methods()) do
    if m:get_name() == "changeMotion" and #(m:get_param_types() or {}) == 6 then change_motion = m end
end
local function layer0(go)
    local m = safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
    return m and safe(m.call, m, "getLayer", 0)
end

-- Extra layers (2026-11-29, "enemy animations need mapping"): an enemy plays more than layer 0 - a lycan: roars and
-- head on layer 3 (bank 1500), face on layer 5 (bank 1300), bot B. The runner adds each active one to its line as
-- "L<layer>:<bank>:<clip>:<frame>" (older versions read only the first 12 numbers and ignore these); the follower
-- plays them on the same layers, like layer 0.
local XL_MAX = 6
local function extra_layers(go)
    local m = safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
    local n = m and safe(m.call, m, "getLayerCount") or 0
    local out, k = {}, 0
    for i = 1, math.min(n, 8) - 1 do
        local l = safe(m.call, m, "getLayer", i)
        local id = l and safe(l.call, l, "get_MotionID")
        local br = l and safe(l.call, l, "get_BlendRate") or 0
        if id and id < 4294967295 and br > 0.05 and k < XL_MAX then
            k = k + 1
            out[#out + 1] = string.format(" L%d:%d:%d:%.1f", i, safe(l.call, l, "get_MotionBankID") or 0, id, safe(l.call, l, "get_Frame") or 0)
        end
    end
    return table.concat(out)
end
local function play_extra_layers(pp, go, now)
    local m = safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
    if not m then return end
    pp.xl_t = pp.xl_t or {}
    for li, x in pairs(pp.xl) do
        local l = safe(m.call, m, "getLayer", li)
        if l then
            local bank, mid = safe(l.call, l, "get_MotionBankID"), safe(l.call, l, "get_MotionID")
            if bank ~= x[1] or mid ~= x[2] then
                local key = x[1] * 100000 + x[2]
                local last = pp.xl_t[li]
                if not last or last.key ~= key or now - last.t > 1.0 then
                    pp.xl_t[li] = { key = key, t = now }
                    pcall(change_motion.call, change_motion, l, math.floor(x[1]), math.floor(x[2]), x[3] + 0.0, 6.0, 2, 0)
                end
            end
        end
    end
end
-- Only for an enemy confirmed this frame (validate): its AI back on.
local function release(id, why)
    local pp = E.puppets[id]
    if not pp then return end
    E.puppets[id] = nil
    local e = E.tracked[id]
    if e and e == pp.e then
        local th = safe(e.up.call, e.up, "get_think")
        if th then pcall(th.call, th, "requestThinkOn(System.Object)", e.up) end
    end
    E.move.released = E.move.released + 1
    log("runs here again (" .. why .. "): " .. id)
end
coop8_enemies_release_all = function()
    if not validate(os.clock()) then return end
    for id in pairs(E.puppets) do release(id, "script reload") end
end

coop8_snapshot_providers = coop8_snapshot_providers or {}
coop8_snapshot_providers[#coop8_snapshot_providers + 1] = function(now)
    if coop8_enemies_gen ~= GEN then return nil end
    if not validate(now) then return nil end
    if coop8_event_running and coop8_event_running(now) then return nil end     -- a scene moves its own actors
    local me = player()
    local mp = me and pos_of(me)
    if not mp then return nil end
    local lines = {}
    for id, e in pairs(E.tracked) do
        if not e.dead and not E.puppets[id] and puppetable(id) then
            local tr = safe(e.go.call, e.go, "get_Transform")
            local p = tr and safe(tr.call, tr, "get_Position")
            if p and p.y > POOL_Y then
                local q = safe(tr.call, tr, "get_Rotation")
                local l0 = layer0(e.go)
                local bank, mid = l0 and safe(l0.call, l0, "get_MotionBankID") or 0, l0 and safe(l0.call, l0, "get_MotionID") or 0
                if q then
                    lines[#lines + 1] = string.format("e %s %.3f %.3f %.3f %.4f %.4f %.4f %.4f %d %d %.1f %.2f %.1f", id, p.x, p.y, p.z, q.x, q.y, q.z, q.w,
                        bank, mid, l0 and safe(l0.call, l0, "get_Frame") or 0, l0 and safe(l0.call, l0, "get_Speed") or 1, dist(p, mp))
                        .. extra_layers(e.go)
                end
            end
        end
    end
    E.move.sent = E.move.sent + #lines
    return lines
end

coop8_snapshot_handlers = coop8_snapshot_handlers or {}
coop8_snapshot_handlers[#coop8_snapshot_handlers + 1] = function(lines, t_friend, now)
    if coop8_enemies_gen ~= GEN then return end
    if not validate(now) then return end
    if coop8_event_running and coop8_event_running(now) then return end         -- no puppets while a scene runs here
    local me = player()
    local mp = me and pos_of(me)
    if not mp then return end
    for _, line in ipairs(lines) do
        local id, rest = line:match("^e (%S+) (.+)$")
        local e = id and E.tracked[id]
        if e and not e.dead and puppetable(id) then                -- (a friend before v0.5 still sends its Duke)
            local f, xl = {}, nil
            for w in rest:gmatch("%S+") do
                local li, lb, lm, lf = w:match("^L(%d+):(%d+):(%d+):(-?[%d%.]+)$")
                if li then xl = xl or {} xl[tonumber(li)] = { tonumber(lb), tonumber(lm), tonumber(lf) }
                elseif #f < 12 then f[#f + 1] = tonumber(w) end
            end
            if #f >= 12 then
                E.move.recv = E.move.recv + 1
                local p = pos_of(e.go)
                local out_here = p and p.y > POOL_Y
                local d_me = out_here and dist(p, mp) or 1e9
                local d_friend = f[12]
                local pp = E.puppets[id]
                if pp and pp.e == e then
                    local take
                    take, pp.nearer_since = coop8_enemies_take_back(d_me, d_friend, pp.nearer_since, now)
                    if take then release(id, "we are clearly nearer")      -- the friend then follows ours
                    else pp.s, pp.recv, pp.xl = f, now, xl end
                -- Only an enemy our own game has brought out: pulling one out of the pool ourselves (v0 did, for
                -- the church-yard scene's lycans) fights the game's own spawning; bot B froze there (2026-11-27).
                -- The friend's game runs it when its player is nearer by OWN_MARGIN, or in a tie when the friend's
                -- game is the host (see is_host). Only a game that receives lines takes a puppet, and a puppet sends
                -- none, so the two games settle on one runner.
                elseif out_here and (d_friend + OWN_MARGIN < d_me or (math.abs(d_me - d_friend) <= OWN_MARGIN and not is_host())) then
                    -- The game's own switch (ThinkBase.requestThinkOff / requestThinkOn, keyed by the asker; RE7 has
                    -- the same). Disabling the Think component instead froze the game when the story then removed
                    -- the enemy (scripted lycans at c02_1_Main 1400 and 1500, 2026-11-27).
                    local th = safe(e.up.call, e.up, "get_think")
                    if th then pcall(th.call, th, "requestThinkOff(System.Object)", e.up) end
                    E.puppets[id] = { id = id, e = e, s = f, recv = now, taken = now, xl = xl }
                    E.move.taken = E.move.taken + 1
                    log("follows the friend's: " .. id)
                end
            end
        end
    end
end

local last_frame_t = nil
local function move_puppets(now)
    local dt = last_frame_t and math.min(now - last_frame_t, 0.1) or 0.016
    last_frame_t = now
    if next(E.puppets) ~= nil and coop8_event_running and coop8_event_running(now) then
        for id in pairs(E.puppets) do release(id, "a scene started here") end
        return
    end
    for id, pp in pairs(E.puppets) do
        local e = E.tracked[id]
        if e ~= pp.e or not e then E.puppets[id] = nil E.move.released = E.move.released + 1
        elseif e.dead then release(id, "dead")
        elseif now - pp.recv > PUPPET_TIMEOUT then release(id, "no word from the friend for " .. PUPPET_TIMEOUT .. " s")
        else
            local s = pp.s
            local tr = safe(e.go.call, e.go, "get_Transform")
            local p = tr and safe(tr.call, tr, "get_Position")
            if p then
                local gliding = pp.taken and now - pp.taken < HANDOVER_S
                local a = 1 - math.exp(-dt / (gliding and HANDOVER_TAU or POS_TAU))
                local far = dist(p, { x = s[1], y = s[2], z = s[3] }) > (gliding and HANDOVER_SNAP or SNAP_DIST)
                if far then a = 1 end
                pcall(tr.call, tr, "set_Position", Vector3f.new(p.x + (s[1] - p.x) * a, p.y + (s[2] - p.y) * a, p.z + (s[3] - p.z) * a))
                local q = safe(tr.call, tr, "get_Rotation")
                if q then
                    local target = Quaternion.new(s[7], s[4], s[5], s[6])          -- (w, x, y, z)
                    local b = far and 1 or (1 - math.exp(-dt / ROT_TAU))
                    local okq, nq = pcall(function() return q:slerp(target, b) end)
                    pcall(tr.call, tr, "set_Rotation", okq and nq or target)
                end
            end
            if pp.xl and change_motion then play_extra_layers(pp, e.go, now) end
            local l0 = layer0(e.go)
            if l0 and change_motion then
                local bank, mid = safe(l0.call, l0, "get_MotionBankID"), safe(l0.call, l0, "get_MotionID")
                if (bank ~= s[8] or mid ~= s[9]) and (pp.clip ~= s[8] * 100000 + s[9] or now - (pp.clip_t or 0) > 1.0) then
                    pp.clip, pp.clip_t = s[8] * 100000 + s[9], now
                    pcall(change_motion.call, change_motion, l0, math.floor(s[8]), math.floor(s[9]), s[10] + 0.0, 6.0, 2, 0)
                elseif bank == s[8] and mid == s[9] then
                    local fr = safe(l0.call, l0, "get_Frame")
                    if fr and math.abs(fr - s[10]) > 20 then pcall(l0.call, l0, "set_Frame", s[10] + 0.0) end
                    pcall(l0.call, l0, "set_Speed", s[11] + 0.0)
                end
            end
        end
    end
end

-- Pool slots held by finished enemies (2026-11-28) ------------------------------------------------------------
-- A request of ours that waits for a free pool slot (E.spawn_retry, state "preparation") gets one when an enemy is
-- put back. The game puts back an enemy whose spawn point the story finished only once the player is far away, so
-- in co-op the friend's next wave could wait here for minutes. While a request of ours waits, an enemy whose spawn
-- point is finished (here, or in the friend's game) is put back with its own EnemyOrder.requestKill() when it is
-- hidden here or more than FREE_DIST from our player. A visible enemy near the player is never taken away.
-- Bot test (copy B, barn, 2026-11-28 17:05): pool 8/8 awake, a 9th request waited in preparation; requestKill on
-- one lycan's order put it back at once and the waiting lycan came out into that slot.
E.friend_done = E.friend_done or {}
E.freed = E.freed or {}
local FREE_EVERY, FREE_DIST, FREE_AGAIN = 2.0, 30.0, 10.0
local free_t = 0
local function free_pool_slots(now)
    if now - free_t < FREE_EVERY then return end
    free_t = now
    if next(E.spawn_retry) == nil then return end
    -- never during a scene or player event: the scene may be using the enemy, and the game parks the player object
    -- at (0, 0, 0) then, so every enemy looks "far" (bot B, barn walk moment c21e156, 2026-11-28)
    if coop8_event_running and coop8_event_running(now) then return end
    local pools = find_all("app.SpawnInstancePool")
    if not pools then return end
    -- spawn point name -> finished (a name used in several folders counts only when all of them are finished)
    local fin = {}
    for id, l in pairs(E.live or {}) do
        local name = id:match("[^/]+$")
        local f = E.friend_done[id] == true or safe(l.info.call, l.info, "get_isCompleted") == true
        if fin[name] == nil then fin[name] = f else fin[name] = fin[name] and f end
    end
    local me = player()
    local mp = me and pos_of(me)
    for _, pool in ipairs(pools) do
        local list = safe(pool.get_field, pool, "SpawnInstanceList")
        local n = list and safe(list.call, list, "get_Count") or 0
        for i = 0, n - 1 do
            local s = safe(list.call, list, "get_Item", i)
            local go = s and safe(s.call, s, "get_instance")
            local a = addr(go)
            if go and a and safe(go.call, go, "get_UpdateSelf") == true and not (E.freed[a] and now - E.freed[a] < FREE_AGAIN) then
                local req = s:get_field("LatestRequester")
                local name = type(req) == "string" and req:match("^(%S+)") or nil
                if name and fin[name] == true then
                    local drawn = safe(go.call, go, "get_DrawSelf") == true
                    local p = pos_of(go)
                    local far = mp and p and dist(mp, p) > FREE_DIST
                    if not drawn or far then
                        local order = safe(s.call, s, "get_order")
                        local ok = order ~= nil and pcall(order.call, order, "requestKill")
                        E.freed[a] = now
                        log("put back in the pool (its spawn point is finished; a waiting enemy needs the slot): " .. name
                            .. (drawn and "" or " (hidden)") .. " ok=" .. tostring(ok))
                    end
                end
            end
        end
    end
end

re.on_frame(function()
    if coop8_enemies_gen ~= GEN then return end
    local now = os.clock()
    -- (2026-11-28, profile) The scene scan in validate costs ~0.45 ms in the village (138 spawn points), so it runs
    -- only on a frame where something below will touch an enemy: puppets move every frame, the rest is timed.
    -- The event handlers and the snapshot provider validate for themselves.
    local due = next(E.puppets) ~= nil or now - poll_t >= POLL_EVERY or now - presence_t >= 0.25
        or (now - free_t >= FREE_EVERY and next(E.spawn_retry) ~= nil)
    if not due then return end
    local okv, v = pcall(validate, now)
    if not okv then log("validate error: " .. tostring(v)) return end
    if not v then return end
    local ok, err = pcall(poll, now)
    if not ok then log("poll error: " .. tostring(err)) end
    ok, err = pcall(poll_presence, now)
    if not ok then log("presence error: " .. tostring(err)) end
    ok, err = pcall(move_puppets, now)
    if not ok then log("puppet error: " .. tostring(err)) end
    ok, err = pcall(free_pool_slots, now)
    if not ok then log("pool error: " .. tostring(err)) end
end)
if coop8_send_event then pcall(coop8_send_event, "erank " .. coop8_enemy_rank) end
log("loaded (generation " .. GEN .. ")")
