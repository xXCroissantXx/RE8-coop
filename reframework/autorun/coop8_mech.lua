-- coop8_mech.lua: village-coop, Heisenberg's fight in the mech (Chapter2_7; v0.6.4). Everybody gets their own mech (each game puts its own
-- player in one, story step c02_7_Main 100), Heisenberg is one and the same (coop8_enemies.lua). Here:
--   * the friend's mech is drawn under their body (before: Ethan sat in the air). It is one model (app.CannonRoader*, object "ri3100"),
--     standing at the player's place, MECH_DOWN m lower, turned as the player is.
--   * the player he doesn't grab: his last move takes one player out of their mech and the fight goes on on foot (step 300). The other game
--     followed the step with its player still in the mech, 50 m off, its cannon useless. So that player gets out the game's own way
--     (app.PlayerOrder.getOffCannonRoader), their mech is put away as the game leaves it, the mech's hint and ammo are closed, and they
--     go to the friend once he has let go of them.
-- Event: wmech <1|0>   our player sits in a mech / doesn't (on change, every 10 s while riding, in the re-sync)
-- SAFETY RULE as everywhere: read from the scene again on every look; pcall around every game call.
--   * going down (coop8_revive.lua): the mech has a health of its own (1500), and with it gone the game is over. The refused game over left our
--     player down in a dead mech: got up, nothing moved again, for good (bots 2026-12-23). So while we ride, the mech is what goes down.
-- Pure:
--   coop8_mech_say(riding, said, ago)              -> the word to send, or nil
--   coop8_mech_leave(riding, step, held, since)    -> does our player get out now
local GEN = (coop8_mech_gen or 0) + 1
coop8_mech_gen = GEN
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local ref_log = log
local function log(msg) if ref_log then pcall(ref_log.info, "[coop8_mech] " .. tostring(msg)) end end
local function err_said(what, e) if not coop8_err_new or coop8_err_new("mech " .. what, e) then log(what .. " error: " .. tostring(e)) end end

local MODEL, BANK, CLIP = "Character/It/it10/200/it10_200_Tank", "Character/It/Animation/it10_200/motbank/it10_200.motbank", 10
local MECH_DOWN, RESEND, LEAVE_AFTER, FOLLOW_MOST = 0.68, 10, 1.0, 40       -- m, s, s, s
local FLOW, ON_FOOT = "c02_7_Main", 300

function coop8_mech_say(riding, said, ago)
    if riding then return (said ~= true or ago > RESEND) and "wmech 1" or nil end
    return said == true and "wmech 0" or nil
end
-- to one who (re)connects: always, also "on foot" (a friend who crashed in the mech came back on foot, and it stayed under them)
function coop8_mech_hello(riding) return riding == true and "wmech 1" or "wmech 0" end
function coop8_mech_leave(riding, step, held, since)
    local n = tonumber(step)
    return riding == true and n ~= nil and n >= ON_FOOT and held ~= true and since >= LEAVE_AFTER
end

-- whose side to go to: the friend an event held last, while they're here; else the first
function coop8_mech_whom(thrown, on) return thrown and on and on[thrown] and thrown or 1 end

local OLD = coop8_mech
if OLD and OLD.destroy then pcall(OLD.destroy) end
coop8_mech = { said = nil, sent_t = -100, look_t = -100, riding = false }
local M = coop8_mech
local function player()
    local pm = sdk.get_managed_singleton("app.PropsManager")
    return pm and safe(pm.get_field, pm, "<Player>k__BackingField")
end
local function send(w) if coop8_send_event then coop8_send_event(w) end end

-- Our own ---------------------------------------------------------------------------------------------------------
local function order_of(me)
    for _, c in ipairs(coop8_elements(me:call("get_Components"))) do
        if c:get_type_definition():get_full_name():find("^app%.PlayerUpdater[FT]PS$") then
            local r = c:get_field("References")
            return r and r:call("get_characterOrder")
        end
    end
end
local function body_held(me, now)
    if coop8_event_running and coop8_event_running(now) then return true end
    local mo = me:call("getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
    local l = mo and mo:call("getLayer", 0)
    return l ~= nil and l:call("get_Jacked") == true
end
local function scene_all(ty)
    local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    return coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof(ty)))
end
-- Our mech, while we ride it: { go, dc = its damage controller, order } or nil (kept, and looked up again when it is gone)
local function own_mech()
    if not M.riding then M.own = nil return nil end
    if M.own and coop8_alive(M.own.go) and coop8_alive(M.own.cfg) then return M.own end
    M.own = nil
    local now = os.clock()
    if now - (M.own_t or -100) < 0.25 then return nil end
    M.own_t = now
    for _, c in ipairs(scene_all("app.CannonRoaderConfigure")) do
        local g = c:call("get_GameObject")
        local u = g:call("get_UpdateSelf") == true and g:call("getComponent(System.Type)", sdk.typeof("app.CharacterUpdater"))
        local core = u and u:call("get_characterCore")
        local dc = core and core:call("get_damageController")
        if dc then M.own = { go = g, cfg = c, dc = dc, order = c:get_field("<order>k__BackingField") } return M.own end
    end
end
function coop8_mech_own() local ok, r = pcall(own_mech) return ok and r or nil end
-- Moreau's boat has a health of its own as well; sunk, there is nothing to get up in: that game over stands (coop8_revive.lua)
function coop8_mech_boat_lost()
    if not M.boat then return false end
    local ok, r = pcall(function()
        for _, c in ipairs(scene_all("app.BoatUpdateBehavior")) do
            local u = c:call("get_GameObject"):call("getComponent(System.Type)", sdk.typeof("app.CharacterUpdater"))
            local core = u and u:call("get_characterCore")
            local dc = core and core:call("get_damageController")
            if dc and dc:call("get_isDead") == true then return true end
        end
        return false
    end)
    return ok and r == true
end
-- its guns: off while it is down
function coop8_mech_guns(on)
    local m = coop8_mech_own()
    if m and m.order then safe(m.order.call, m.order, on and "enableShoot" or "disableShoot") end
end
local function get_out(me)
    if coop8_revive_raise then coop8_revive_raise("The fight goes on on foot") end        -- (down in a mech that is put away)
    local od = order_of(me)
    if not od then return false end
    od:call("getOffCannonRoader()")
    for _, c in ipairs(scene_all("app.CannonRoaderConfigure")) do
        local g = c:call("get_GameObject")
        g:call("set_DrawSelf", false) g:call("set_UpdateSelf", false)
    end
    for _, ty in ipairs({ "app.GUIGuide", "app.GUIRemainAmmo" }) do
        for _, d in ipairs(scene_all(ty)) do safe(function() d:call("get_order"):call("hide", false, true, true, nil) end) end
    end
    return true
end
-- to the friend he threw out (a party: that one, not the first)
local function go_to_them(now)
    if not coop8_go_to_friend then return false end
    local k = coop8_mech_whom(M.thrown, coop8_slots_on)
    local back = coop8_use and coop8_use(k)
    local ok, r = pcall(coop8_go_to_friend, now)
    if back then coop8_use(back) end
    return ok and r
end
local function look(now)
    if now - M.look_t < (M.riding and 0.25 or 1.0) and now >= M.look_t then return end
    M.look_t = now
    local core = coop8_player_core and coop8_player_core()
    if not core then M.riding, M.free_t = false, nil return end
    M.riding = safe(core.call, core, "get_isRideCannonRoader") == true
    M.boat = safe(core.call, core, "get_isRideBoat") == true          -- (Moreau's reservoir; for coop8_press.lua)
    coop8_mech_own()
    local w = coop8_mech_say(M.riding, M.said, now - M.sent_t)
    if w then M.said, M.sent_t = M.riding, now send(w) end
    if M.follow_t then                             -- out of the mech: to the friend, once he has let go of them
        if now - M.follow_t > FOLLOW_MOST then M.follow_t = nil
        elseif now - M.follow_t > 0.5 and not M.friend_held and go_to_them(now) then M.follow_t = nil end
        return
    end
    if not M.riding then M.free_t = nil return end
    local me = player()
    local step = (coop8_story_flows and coop8_story_flows() or {})[FLOW]
    if not me or not coop8_mech_leave(true, step, false, LEAVE_AFTER) or body_held(me, now) then M.free_t = nil return end
    M.free_t = M.free_t or now
    if not coop8_mech_leave(true, step, false, now - M.free_t) or M.friend_held then
        if now - M.free_t < FOLLOW_MOST then return end      -- (still held after that long: out all the same)
    end
    if get_out(me) then
        M.free_t, M.follow_t = nil, now
        log("the fight goes on on foot (step " .. tostring(step) .. "): our player is out of the mech")
    end
end

-- The friend's -----------------------------------------------------------------------------------------------------
local F = { on = false }
M.F = F
local function drop()
    if coop8_alive(F.go) then pcall(F.go.call, F.go, "destroy", F.go) end
    F.go, F.mo, F.posed, F.shown = nil, nil, false, false
end
M.destroy = function()
    drop()
    for _, f in pairs(coop8_slot_data and coop8_slot_data.mech or {}) do      -- (the other friends')
        if f ~= F and coop8_alive(f.go) then pcall(f.go.call, f.go, "destroy", f.go) f.go = nil end
    end
end
if coop8_slot_swaps then
    coop8_slot_data.mech = {}
    coop8_slot_swaps.mech = function(from, to)
        local all = coop8_slot_data.mech
        all[from] = F
        F = all[to] or { on = false }
        M.F = F
    end
    coop8_slot_drops.mech = function() drop() F.on, F.held = false, false end
    coop8_ev_any.wmech = true
end
local change = nil
for _, m in ipairs(sdk.find_type_definition("via.motion.TreeLayer"):get_methods()) do
    if m:get_name() == "changeMotion" and #(m:get_param_types() or {}) == 6 then change = m end
end
local function build(me)
    drop()
    local folder = me:call("get_Folder")
    if not folder then return end
    local go = coop8_weapons_rest_model("coop8_friend_mech", MODEL, folder)
    if not go then return end
    F.go = go
    local mo = go:call("getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
    local r = sdk.create_resource("via.motion.MotionBankResource", BANK)
    r:add_ref()
    local bank = r:create_holder("via.motion.MotionBankResourceHolder")
    bank:add_ref()
    local tl = sdk.create_instance("via.motion.TreeLayer"):add_ref() safe(tl.call, tl, ".ctor")
    mo:call("setLayerCount", 1) mo:call("setLayer", 0, tl)
    mo:call("set_MotionBankAsset", bank)
    mo:call("setupMotionBank")
    F.mo = mo
    log("the friend's mech is built")
end
local function pose()
    if F.posed or not F.mo or not change then return F.posed end
    if (tonumber(safe(F.mo.call, F.mo, "getActiveMotionBankCount") or 0) or 0) == 0 then return false end
    local l = F.mo:call("getLayer", 0)
    if l and pcall(change.call, change, l, 0, CLIP, 0.0, 6.0, 2, 0) then l:call("set_Speed", 1.0) F.posed = true end
    return F.posed
end
local function in_play()
    if not player() then return false end
    local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
    return not (stm and safe(stm.call, stm, "get_isRunningTransition") == true)
end
local function place()
    local root, shown = nil, false
    if coop8_ghost_body then root, shown = coop8_ghost_body() end
    if not root or not shown then return false end
    local tr = root:call("get_Transform")
    local p, q = tr:call("get_Position"), tr:call("get_Rotation")
    local t = F.go:call("get_Transform")
    t:call("set_Position", Vector3f.new(p.x, p.y - MECH_DOWN, p.z))
    t:call("set_Rotation", q)
    return true
end
local function friend_look(now)
    if F.go and not coop8_alive(F.go) then F.go, F.mo, F.posed, F.shown = nil, nil, false, false end
    if not F.on then if F.go then drop() end return end
    if not in_play() then return end
    if not F.go then
        if now - (F.try_t or -100) < 0.5 or not (coop8_weapons_file_ready and coop8_weapons_file_ready(MODEL)) then return end
        F.try_t = now
        build(player())
    end
    if not F.go then return end
    local show = pose() and place()
    if show ~= F.shown then F.go:call("set_DrawSelf", show == true) F.shown = show end
end

local function each_friend(f) if coop8_each_friend then coop8_each_friend(f) else f() end end
re.on_frame(function()
    if coop8_mech_gen ~= GEN then return end
    local now = os.clock()
    local ok, e = pcall(look, now)
    if not ok then err_said("look", e) end
    local held = false
    each_friend(function()
        local ok2, e2 = pcall(friend_look, now)
        if not ok2 then err_said("friend", e2) end
        held = held or F.held == true
        if F.held == true and F.on then M.thrown = coop8_slot or 1 end
    end)
    M.friend_held = held
end)
-- (placed again just before the drawing, from this frame's body: coop8_carry.lua's reason)
re.on_pre_application_entry("PrepareRendering", function()
    if coop8_mech_gen ~= GEN then return end
    each_friend(function()
        if not (F.shown and F.go) then return end
        local ok, e = pcall(function() if in_play() and coop8_alive(F.go) then place() end end)
        if not ok then err_said("place", e) end
    end)
end)

coop8_resync_providers = coop8_resync_providers or {}
coop8_resync_providers[#coop8_resync_providers + 1] = function()
    if coop8_mech_gen ~= GEN then return nil end
    return { coop8_mech_hello(M.riding) }
end
if coop8_resync_personal then coop8_resync_personal[coop8_resync_providers[#coop8_resync_providers]] = true end
coop8_event_handlers = coop8_event_handlers or {}
coop8_event_handlers[#coop8_event_handlers + 1] = function(text)
    if coop8_mech_gen ~= GEN then return end
    if text:sub(1, 6) == "wjack " then F.held = text ~= "wjack -" return end      -- (an event or a grab has their body; coop8_weapons.lua)
    local on = text:match("^wmech ([01])$")
    if on then
        if (on == "1") ~= F.on then log("the friend is " .. (on == "1" and "in a mech" or "out of the mech")) end
        F.on = on == "1"
        if not F.on then F.held = nil end
    end
end
log("loaded (generation " .. GEN .. ")")
