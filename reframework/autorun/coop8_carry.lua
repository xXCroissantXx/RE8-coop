-- coop8_carry.lua: village-coop, what the friend carries in their arms (the baby at the start of the game).
-- Owner, 2026-11-28: "at the start of the game the other Ethan isn't holding a baby but has the pose".
-- RE8 facts (NOTES.md): while Ethan carries Rose, the player has a child GameObject "pl5000" on joint "L_Wep" (local
-- offset 0): body mesh Character/Ch/ch09/0000/0000/ch09_0000_Body (skinned, Motion with motion bank
-- Character/Ch/Animation/ch01_0000/motbank/ch09_0000Bank.motbank, clip 2), children pl5000_Hair and pl5000_Head
-- (face mesh, its own facial motion bank) with pl5000_EyeBase / pl5000_Eye under it; hair and eyes have no Motion of
-- their own (they follow the body's / head's skeleton).
-- Shared here: the sender tells what is carried (mesh paths, bank, clip); the receiver builds a copy on the friend's
-- body at the same joint, plays the same clip, and hides it with the body (scenes, body hidden in the menu).
-- Event (coop8_ghost.lua's reliable channel; re-sent every 10 s and in the re-sync):
--   wcarry <name> <joint> <body mesh> <bank> <clip> <part mesh;part mesh...>     or   wcarry -
-- (paths without ".mesh"; a part named "+<mesh>" goes under the head part, which comes first)
-- SAFETY RULE as everywhere: everything is read from the scene again on every look; pcall around every game call.

local GEN = (coop8_carry_gen or 0) + 1
coop8_carry_gen = GEN
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local ref_log = log
local function log(msg) if ref_log then pcall(ref_log.info, "[coop8_carry] " .. tostring(msg)) end end

local POLL_EVERY, RESEND_EVERY = 0.5, 10.0
local CARRIED = { pl5000 = true }          -- children of the player that are "carried" (the baby)

coop8_carry = coop8_carry or {}
local C = coop8_carry
if C.destroy then pcall(C.destroy) end       -- a reload removes the previous generation's copy

local function player()
    local pm = sdk.get_managed_singleton("app.PropsManager")
    return pm and safe(pm.get_field, pm, "<Player>k__BackingField")
end
local function mesh_path(go)
    local m = safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.render.Mesh"))
    local r = m and safe(m.call, m, "getMesh")
    local s = r and safe(r.call, r, "ToString")
    s = s and s:match("Resource%[(.-)%]") or s
    return s and s:gsub("%.mesh$", "") or nil
end

-- What this game's player carries now: a signature string, or nil.
local function read_mine()
    local go = player()
    local tr = go and safe(go.call, go, "get_Transform")
    local ch = tr and safe(tr.call, tr, "get_Child")
    while ch do
        local g = safe(ch.call, ch, "get_GameObject")
        local name = g and safe(g.call, g, "get_Name")
        if name and CARRIED[name] and safe(g.call, g, "get_DrawSelf") == true then
            local gt = safe(g.call, g, "get_Transform")
            local joint = gt and safe(gt.call, gt, "get_ParentJoint") or "L_Wep"
            local body = mesh_path(g)
            local mo = safe(g.call, g, "getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
            local bank = mo and safe(function() return mo:call("get_MotionBankAsset"):call("ToString") end)
            bank = bank and bank:match("Resource%[(.-)%]") or bank
            local l0 = mo and safe(mo.call, mo, "getLayer", 0)
            local clip = l0 and safe(l0.call, l0, "get_MotionID") or 0
            local parts = {}
            local pc = gt and safe(gt.call, gt, "get_Child")
            while pc do                       -- the head first, then the rest; the head's children marked "+"
                local pg = safe(pc.call, pc, "get_GameObject")
                local pm = pg and mesh_path(pg)
                if pm then
                    local head = (safe(pg.call, pg, "get_Name") or ""):find("Head") ~= nil
                    -- a part with its own animation (the face: facial bank, clip 1 = blinking, eyes open, mouth
                    -- moving) is sent as "mesh@bank@clip" (owner 2026-11-28: the friend's baby had its eyes and
                    -- mouth closed)
                    local pmo = safe(pg.call, pg, "getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
                    local pb = pmo and safe(function() return pmo:call("get_MotionBankAsset"):call("ToString") end)
                    pb = pb and pb:match("Resource%[(.-)%]") or pb
                    local pl = pmo and safe(pmo.call, pmo, "getLayer", 0)
                    local pclip = pl and safe(pl.call, pl, "get_MotionID")
                    if pb and pclip and pclip < 4294967295 then pm = pm .. "@" .. pb .. "@" .. tostring(pclip) end
                    if head then table.insert(parts, 1, pm) else parts[#parts + 1] = pm end
                    if head then
                        local hc = safe(function() return pg:call("get_Transform"):call("get_Child") end)
                        while hc do
                            local hm = mesh_path(hc:call("get_GameObject"))
                            if hm then parts[#parts + 1] = "+" .. hm end
                            hc = safe(hc.call, hc, "get_Next")
                        end
                    end
                end
                pc = safe(pc.call, pc, "get_Next")
            end
            if body and bank then
                return string.format("%s %s %s %s %d %s", name, joint, body, bank, clip, #parts > 0 and table.concat(parts, ";") or "-")
            end
        end
        ch = safe(ch.call, ch, "get_Next")
    end
    return nil
end

-- What counts as a different carried thing: its name, joint, body and parts, not the clips (the body's, " <n> ", and
-- each animated part's, "@<n>" at its end: the face's blinks rebuilt the whole model; audit 2026-12-18). The clips
-- still arrive with the re-sends and are played (pose).
function coop8_carry_mask_parts(parts)
    return (tostring(parts):gsub("@%d+;", "@#;"):gsub("@%d+$", "@#"))
end
function coop8_carry_key(sig)
    if not sig then return nil end
    return coop8_carry_mask_parts((sig:gsub(" %d+ ", " # ", 1)))
end
local mine, sent_t, poll_t = nil, -100, -100
-- for coop8_weapons.lua: does our player carry something (the baby) as of the last look
function coop8_carry_mine() return coop8_carry_gen == GEN and mine ~= nil end
local function poll_send(now)
    if now - poll_t < POLL_EVERY then return end
    poll_t = now
    local sig = read_mine()
    -- the clip changes often (the baby's own idle variations): only the name/parts count as a change
    local key = coop8_carry_key(sig)
    local mkey = coop8_carry_key(mine)
    if key ~= mkey or (sig and now - sent_t > RESEND_EVERY) then
        mine, sent_t = sig, now
        if coop8_send_event then coop8_send_event("wcarry " .. (sig or "-")) end
    end
end

-- The friend's carried thing, built here --------------------------------------------------------------------
local B = { go = nil, sig = nil, motion = nil, motions = {}, clip = 0, posed = false, parts = {} }
C.B = B
local function destroy()
    for _, p in ipairs(B.parts or {}) do if coop8_alive(p) then pcall(p.call, p, "destroy", p) end end
    if coop8_alive(B.go) then pcall(B.go.call, B.go, "destroy", B.go) end
    B.go, B.motion, B.motions, B.posed, B.parts = nil, nil, {}, false, {}
end
C.destroy = destroy
-- Friend k's carried thing (parties of up to 4, 2026-12-22: coop8_use in coop8_ghost.lua)
if coop8_slot_swaps then
    coop8_slot_data.carry = {}
    coop8_slot_swaps.carry = function(from, to)
        local all = coop8_slot_data.carry
        all[from] = B
        B = all[to] or { motions = {}, clip = 0, posed = false, parts = {} }
        C.B = B
    end
    coop8_slot_drops.carry = function() destroy() end
    coop8_ev_any.wcarry, coop8_ev_any.wcsnd = true, true
end
local function each_friend(f) if coop8_each_friend then coop8_each_friend(f) else f() end end

local function add_mesh(go, path)
    local m = go:call("createComponent(System.Type)", sdk.typeof("via.render.Mesh"))
    if not m then return end
    m = m:add_ref(); safe(m.call, m, ".ctor()")
    local r = sdk.create_resource("via.render.MeshResource", path .. ".mesh"); r:add_ref()
    local h = r:create_holder("via.render.MeshResourceHolder"); h:add_ref()
    local mr = sdk.create_resource("via.render.MeshMaterialResource", path .. ".mdf2"); mr:add_ref()
    local mh = mr:create_holder("via.render.MeshMaterialResourceHolder"); mh:add_ref()
    m:call("setMesh", h); m:call("set_Material", mh)
    safe(m.call, m, "set_DrawDefault", true); safe(m.call, m, "set_DrawShadowCast", true)
end
local function new_go(name, folder)
    local create = sdk.find_type_definition("via.GameObject"):get_method("create(System.String, via.Folder)")
    local go = create:call(nil, name, folder)
    if not go then return nil end
    go = go:add_ref(); safe(go.call, go, ".ctor")
    safe(go.call, go, "set_DrawSelf", false)
    return go
end

-- A Motion with the given bank on `go` (the body's skeleton clip). Returns the Motion.
local function add_motion(go, bank_path)
    local r = sdk.create_resource("via.motion.MotionBankResource", bank_path)
    local bank = r and r:add_ref() and r:create_holder("via.motion.MotionBankResourceHolder")
    local mo = go:call("createComponent(System.Type)", sdk.typeof("via.motion.Motion"))
    if not (mo and bank) then return nil end
    bank:add_ref()
    mo = mo:add_ref(); safe(mo.call, mo, ".ctor()")
    local tl = sdk.create_instance("via.motion.TreeLayer"):add_ref(); safe(tl.call, tl, ".ctor")
    mo:call("setLayerCount", 1); mo:call("setLayer", 0, tl)
    local db = sdk.create_instance("via.motion.DynamicMotionBank")
    if db then db = db:add_ref(); safe(db.call, db, ".ctor"); safe(mo.call, mo, "setDynamicMotionBankCount", 1); safe(mo.call, mo, "setDynamicMotionBank", 0, db) end
    mo:call("set_MotionBankAsset", bank)
    safe(mo.call, mo, "setupMotionBank")
    return mo
end

-- in play: a placed player, no load running (an object made during the loading screen was gone once the game
-- was in: the bot's copy of the friend's baby never showed, 2026-11-28)
local function in_play()
    local go = player()
    local v = go and safe(function() return go:call("get_Transform"):call("get_Position") end)
    if not v or math.abs(v.x) + math.abs(v.y) + math.abs(v.z) < 0.01 then return false end
    local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
    if stm and safe(stm.call, stm, "get_isRunningTransition") == true then return false end
    return true
end

local function build(info)
    destroy()
    local me = player()
    local folder = me and safe(me.call, me, "get_Folder")
    if not folder then return end
    local go = new_go("coop8_friend_carry", folder)
    if not go then log("couldn't create the friend's carried object") return end
    add_mesh(go, info.body)
    -- the body is skinned: a Motion with its own bank (by path; the same bank our own baby uses), posed by the clip
    B.motion, B.clip, B.posed, B.motions = add_motion(go, info.bank), info.clip, false, {}
    if B.motion then B.motions[#B.motions + 1] = { mo = B.motion, clip = nil } end     -- nil: the body's clip (B.clip)
    local cs = go:call("createComponent(System.Type)", sdk.typeof("via.render.ComputeSkinning"))
    if cs then cs = cs:add_ref(); safe(cs.call, cs, ".ctor()") end
    -- parts: children of the body (hair, head), the head's own children under the head
    local gtr = go:call("get_Transform")
    local head_tr = nil
    for pi, p in ipairs(info.parts) do
        local under_head = p:sub(1, 1) == "+"
        local spec = under_head and p:sub(2) or p
        local path, pbank, pclip = spec:match("^([^@]+)@([^@]+)@(%d+)$")
        if not path then path = spec end
        local pg = new_go("coop8_friend_carry_part", folder)
        if pg then
            add_mesh(pg, path)
            if pbank then
                -- its own animation (the real head plays the facial bank and also takes its joints from the body)
                local fm = add_motion(pg, pbank)
                if fm then B.motions[#B.motions + 1] = { mo = fm, clip = tonumber(pclip), part = pi } end
            end
            local pcs = pg:call("createComponent(System.Type)", sdk.typeof("via.render.ComputeSkinning"))
            if pcs then pcs = pcs:add_ref(); safe(pcs.call, pcs, ".ctor()") end
            local ptr = pg:call("get_Transform")
            local parent = (under_head and head_tr) or gtr
            pcall(ptr.call, ptr, "set_Parent", parent)
            pcall(ptr.call, ptr, "set_LocalPosition", Vector3f.new(0, 0, 0))
            pcall(ptr.call, ptr, "set_LocalRotation", Quaternion.new(1, 0, 0, 0))
            -- Each part has its own copy of the skeleton (hair 121 joints like the body, face 300, eyes from "Head").
            -- In the real baby every part has Transform.SameJointsConstraint on: it takes its joints from its parent
            -- by name. Without it the parts stayed in their rest pose: no head, then hair and eyes floating by the
            -- friend's hip ("a random set of hair and eyes on the ground", owner 2026-11-28).
            pcall(ptr.call, ptr, "set_SameJointsConstraint", true)
            safe(pg.call, pg, "set_UpdateSelf", true)
            if not under_head and path:find("Face") then head_tr = ptr end
            B.parts[#B.parts + 1] = pg
        end
    end
    safe(go.call, go, "set_UpdateSelf", true)
    B.go = go
    log("friend's carried " .. info.name .. " built: " .. info.body .. " + " .. #info.parts .. " parts")
end

local change = nil
for _, m in ipairs(sdk.find_type_definition("via.motion.TreeLayer"):get_methods()) do
    if m:get_name() == "changeMotion" and #(m:get_param_types() or {}) == 6 then change = m end
end
-- Each Motion plays its clip; a Motion already on its clip is left alone (the 10 s re-sends restarted the body's
-- loop, so its movement looked weaker than the real baby's, owner 2026-11-28).
local function pose()
    if not change then return end
    local all_posed = #B.motions > 0
    for _, e in ipairs(B.motions or {}) do
        local mo, want = e.mo, e.clip or B.clip
        local active = tonumber(safe(mo.call, mo, "getActiveMotionBankCount") or 0) or 0
        local layer = active > 0 and safe(mo.call, mo, "getLayer", 0)
        if not layer then all_posed = false
        elseif safe(layer.call, layer, "get_MotionID") ~= want then
            if pcall(change.call, change, layer, 0, want, 0.0, 6.0, 2, 0) then safe(layer.call, layer, "set_Speed", 1.0)
            else all_posed = false end
        end
    end
    B.posed = all_posed
end
local function qmul(a, b)
    return Quaternion.new(a.w * b.w - a.x * b.x - a.y * b.y - a.z * b.z, a.w * b.x + a.x * b.w + a.y * b.z - a.z * b.y,
        a.w * b.y - a.x * b.z + a.y * b.w + a.z * b.x, a.w * b.z + a.x * b.y - a.y * b.x + a.z * b.w)
end
local function move()
    if B.go and not coop8_alive(B.go) then
        log("friend's carried object was lost (its folder went away): building it again")
        B.go, B.parts, B.motion, B.motions = nil, {}, nil, {}
    end
    if not B.go and B.info and in_play() and os.clock() - (B.rebuild_t or -100) > 2 then
        B.rebuild_t = os.clock()
        local ok, err = pcall(build, B.info)
        if not ok then log("build error: " .. tostring(err)) end
    end
    if not B.go then return end
    pose()
    local root, shown = nil, false
    if coop8_ghost_body then root, shown = coop8_ghost_body() end
    local tr = root and safe(root.call, root, "get_Transform")
    local j = tr and B.info and safe(tr.call, tr, "getJointByName", B.info.joint)
    local jp = j and safe(j.call, j, "get_Position")
    local jr = j and safe(j.call, j, "get_Rotation")
    local show = jp ~= nil and jr ~= nil and shown == true and B.posed == true
    if jp and jr then
        local gtr = safe(B.go.call, B.go, "get_Transform")
        if gtr then pcall(gtr.call, gtr, "set_Position", jp) pcall(gtr.call, gtr, "set_Rotation", jr) end
    end
    safe(B.go.call, B.go, "set_DrawSelf", show)
    for _, p in ipairs(B.parts) do safe(p.call, p, "set_DrawSelf", show) end
    local me = show and player()
    B.shown_pk = me and safe(me.get_address, me) or nil
end

re.on_frame(function()
    if coop8_carry_gen ~= GEN then return end
    local now = os.clock()
    local ok, err = pcall(poll_send, now)
    if not ok and (not coop8_err_new or coop8_err_new("carry send", err)) then log("send error: " .. tostring(err)) end
    each_friend(function()
        ok, err = pcall(move)
        if not ok and (not coop8_err_new or coop8_err_new("carry move", err)) then log("move error: " .. tostring(err)) end
    end)
end)
-- The friend's carried object is placed again just before the drawing, from this frame's joint, as their guns are
-- (coop8_weapons' place_on_body: the body is placed before LateUpdateBehavior, and an object set at the end of the frame
-- was drawn the next one, a frame's step behind their hands; review 2026-12-02). Only while shown, under the player it
-- was shown with (a load's new player: the old one's objects are gone), in play.
local function place_carried()
    if not (B.go and B.shown_pk and B.info) then return end
    local ok, err = pcall(function()
        if not in_play() then return end
        local me = player()
        if not me or safe(me.get_address, me) ~= B.shown_pk then return end
        local root, shown = nil, false
        if coop8_ghost_body then root, shown = coop8_ghost_body() end
        if not root or not shown then return end
        local tr = safe(root.call, root, "get_Transform")
        local j = tr and safe(tr.call, tr, "getJointByName", B.info.joint)
        local jp, jr = j and safe(j.call, j, "get_Position"), j and safe(j.call, j, "get_Rotation")
        local gtr = jp and jr and safe(B.go.call, B.go, "get_Transform")
        if gtr then pcall(gtr.call, gtr, "set_Position", jp) pcall(gtr.call, gtr, "set_Rotation", jr) end
    end)
    if not ok and not B.place_err then B.place_err = true log("the friend's carried object before the drawing: " .. tostring(err)) end
end
re.on_pre_application_entry("PrepareRendering", function()
    if coop8_carry_gen == GEN then each_friend(place_carried) end
end)

coop8_resync_providers = coop8_resync_providers or {}
coop8_resync_providers[#coop8_resync_providers + 1] = function()
    if coop8_carry_gen ~= GEN then return nil end
    return { "wcarry " .. (read_mine() or "-") }
end
coop8_resync_personal = coop8_resync_personal or {}          -- (this file loads before coop8_ghost.lua: it was never marked, review 2026-12-24)
coop8_resync_personal[coop8_resync_providers[#coop8_resync_providers]] = true

coop8_event_handlers = coop8_event_handlers or {}
coop8_event_handlers[#coop8_event_handlers + 1] = function(text)
    if coop8_carry_gen ~= GEN then return end
    if text == "wcarry -" then
        if B.go then log("friend no longer carries anything") end
        B.sig, B.info = nil, nil destroy() return
    end
    local name, joint, body, bank, clip, parts = text:match("^wcarry (%S+) (%S+) (%S+) (%S+) (%d+) (%S+)$")
    if not name then return end
    local key = name .. " " .. body .. " " .. coop8_carry_mask_parts(parts)
    local list = {}
    if parts ~= "-" then for p in parts:gmatch("[^;]+") do list[#list + 1] = p end end
    B.info = { name = name, joint = joint, body = body, bank = bank, clip = tonumber(clip) or 0, parts = list }
    B.clip = B.info.clip
    if key ~= B.sig or not B.go then
        B.sig = key
        destroy()
        if in_play() then
            local ok, err = pcall(build, B.info)
            if not ok then log("build error: " .. tostring(err)) destroy() end
        end
    else                                 -- the same thing: its parts' clips from this line (the face's blinks...)
        for _, e in ipairs(B.motions or {}) do
            local pc = e.part and list[e.part] and list[e.part]:match("@[^@]+@(%d+)$")
            if pc then e.clip = tonumber(pc) end
        end
    end                                  -- (pose() moves a Motion only when its clip differs)
end

-- Only the host carries Rose (owner 2026-12-21) -----------------------------------------------------------------
-- "I think only the host should hold baby rose and only he should get the little cutscene while walking up the stairs
-- but the other players hear it and have that flag checked."
-- RE8 facts (bots A and B, the opening, 2026-12-21):
--   * the game puts Rose in the player's arms with app.PlayerCoreBase.requestHoldBaby (twice, as the opening scene
--     ends, story node c01_Main 300) and takes her out with requestEndHoldBaby (the crib's scene c10e050_00). Both
--     work at any moment when called by hand: End leaves pl5000 where it was, parentless and drawn (a baby in the
--     air); Hold puts her back from anywhere. The core is the updater's get_characterCore (not a component).
--   * "the little cutscene": two app.BabyFussyArea zones (foot of the stairs -1.9 -499.0 5.3; upstairs -3.8 -496.1
--     -8.0). A contact asks Pl5000Updater.requestPreFussy, 1.5 s later requestDandle (the camera turns to Rose, Ethan
--     rocks her), and the zone switches itself off for good (its GameObject's DrawSelf and UpdateSelf false).
--   * Rose's sounds come from the containers of pl5000 and pl5000_Head (WwiseContainerApp.triggered).
--   * the host's crib scene is replayed in the guest's game (coop8_story.lua) and uses the baby in the PLAYER's arms:
--     with empty arms it showed an empty crib and left the guest's baby downstairs.
-- So, in a guest's game (session state "joined") while the host is here:
--   * the game's wish to carry is remembered and the request skipped; a guest who joins already carrying has her
--     taken (looked at twice a second). Our own baby is hidden meanwhile: the host's is drawn on their body (above).
--   * the zones do nothing for us; when the host's fires, ours is switched off the way the game does ("wfussed x y z",
--     re-sent in the re-sync), and Rose's sounds are played at the host's body ("wcsnd <container> <trigger id>").
--   * for a scene of the host's replayed here, she is lent to our arms first (coop8_carry_scene_start), so the crib's
--     scene puts her in our crib too; the scene's own End request ends the wish.
--   * no longer a guest (the session left, or we host), or the host gone for GIVE_AFTER s: she is given back, so a
--     game on its own can always go on.
local GIVE_AFTER = 5.0
local BABY_SND = { pl5000 = true, pl5000_Head = true }
-- Pure. guest: we are a guest; friend_here: the host's samples arrive; wish: the game wants her carried (nil: not
-- known); holding: she is in our arms; lent: for a scene of the host's; apart_for: s without the host's samples.
-- Returns what to do ("take", "give", nil) and whether our own baby is hidden.
function coop8_carry_host_only(guest, friend_here, wish, holding, lent, apart_for)
    if wish ~= true then return nil, false end
    local withheld = guest == true and (friend_here == true or (apart_for or 0) < GIVE_AFTER) and not lent
    if withheld then return holding and "take" or nil, true end
    return (not holding) and "give" or nil, false
end
function coop8_carry_snd_format(name, id) return "wcsnd " .. tostring(name) .. " " .. tostring(id) end
function coop8_carry_snd_parse(text)
    local n, id = tostring(text):match("^wcsnd (%S+) (%d+)$")
    if not n or not BABY_SND[n] then return nil end
    return n, tonumber(id)
end
function coop8_carry_zone_format(x, y, z) return string.format("wfussed %.1f %.1f %.1f", x, y, z) end
function coop8_carry_zone_parse(text)
    local x, y, z = tostring(text):match("^wfussed (%-?[%d%.]+) (%-?[%d%.]+) (%-?[%d%.]+)$")
    if not x then return nil end
    return tonumber(x), tonumber(y), tonumber(z)
end

C.H = C.H or {}
local H = C.H            -- wish, by_us, lent_t, apart_t, hid, pk (the player it is about), zones_off, counters
H.snd_sent, H.snd_played, H.took, H.gave, H.skipped, H.zone_skips = H.snd_sent or 0, H.snd_played or 0, H.took or 0, H.gave or 0, H.skipped or 0, H.zone_skips or 0
H.zones_off = H.zones_off or {}
local function is_guest()
    local s = coop8_session and safe(coop8_session)
    return type(s) == "table" and s.state == "joined"
end
local function friend_here() return coop8_friend_pos ~= nil and safe(coop8_friend_pos, os.clock()) ~= nil end
local function player_core() return coop8_player_core and coop8_player_core() or nil end       -- (coop8_items.lua)
local function scene_all(tn)
    local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    local arr = sc and safe(sc.call, sc, "findComponents(System.Type)", sdk.typeof(tn))
    return arr and coop8_elements and safe(coop8_elements, arr) or {}
end
-- the game's own baby (ours has no updater): its updater and GameObject
local function own_baby()
    local u = scene_all("app.Pl5000Updater")[1]
    return u, u and safe(u.call, u, "get_GameObject")
end
local function lent(now) return H.lent_t ~= nil and (now - H.lent_t < 3.0 or (coop8_event_running ~= nil and coop8_event_running(now) == true)) end
local function withheld_now()
    local now = os.clock()
    local _, hide = coop8_carry_host_only(is_guest(), friend_here(), H.wish, false, lent(now), H.apart_t and (now - H.apart_t) or 0)
    return hide == true
end
local function ask(core, what)
    H.by_us = true
    local ok, err = pcall(core.call, core, what)
    H.by_us = false
    if not ok then log(what .. " failed: " .. tostring(err)) end
    return ok
end
-- The game's requests (hooks below). true: skip the game's own.
coop8_carry_on_hold = function()
    if coop8_carry_gen ~= GEN or H.by_us then return false end
    if H.wish ~= true then log("the game wants Rose carried") end
    H.wish = true
    if not withheld_now() then return false end
    H.skipped = H.skipped + 1
    return true
end
coop8_carry_on_end = function()
    if coop8_carry_gen ~= GEN or H.by_us then return end
    if H.wish == true then log("the game takes Rose out of our arms" .. (H.lent_t and " (lent for the host's scene)" or "")) end
    H.wish, H.lent_t = false, nil
end
-- (a zone's callbacks run for every contact of every physics step: ~1300 a second while a player stands in one, bot A;
-- the answer is kept for 0.1 s)
local zone_t, zone_skip = -100, false
coop8_carry_on_zone = function()
    if coop8_carry_gen ~= GEN then return false end
    local now = os.clock()
    if now - zone_t > 0.1 then zone_t, zone_skip = now, withheld_now() end
    if zone_skip then H.zone_skips = H.zone_skips + 1 end
    return zone_skip
end
-- A scene of the host's is about to be played here (coop8_story.lua): the game's scenes expect what the game set up.
function coop8_carry_scene_start(name)
    if coop8_carry_gen ~= GEN or not withheld_now() then return end
    H.lent_t = os.clock()
    local core = player_core()
    local _, go = own_baby()
    if go then pcall(go.call, go, "set_DrawSelf", true) end
    H.hid = false
    if core and safe(core.call, core, "get_isHoldBaby") ~= true and ask(core, "requestHoldBaby") then H.gave = H.gave + 1 end
    log("Rose lent to our arms for the host's scene " .. tostring(name))
end
if not coop8_carry_hold_hooked then
    coop8_carry_hold_hooked = true
    local function skipping(name)
        return function(args)
            local h = _G[name]
            local ok, r = true, false
            if h then ok, r = pcall(h, args) end
            if not ok then log(name .. ": " .. tostring(r)) return end
            if r == true then return sdk.PreHookResult.SKIP_ORIGINAL end
        end
    end
    local function keep(r) return r end
    local core = sdk.find_type_definition("app.PlayerCoreBase")
    local mh, me = core and core:get_method("requestHoldBaby"), core and core:get_method("requestEndHoldBaby")
    if mh and me then
        sdk.hook(mh, skipping("coop8_carry_on_hold"), keep)
        sdk.hook(me, skipping("coop8_carry_on_end"), keep)
    else log("no PlayerCoreBase.requestHoldBaby here: everyone carries their own Rose") end
    local zt = sdk.find_type_definition("app.BabyFussyArea")
    for _, mn in ipairs({ "onContactSync", "onOverlappingSync", "onContactCallDirectMotionID" }) do
        local m = zt and zt:get_method(mn)
        if m then sdk.hook(m, skipping("coop8_carry_on_zone"), keep) end
    end
    for _, m in ipairs(sdk.find_type_definition("app.WwiseContainerApp"):get_methods()) do
        if m:get_name() == "triggered" then
            sdk.hook(m, function(args) local h = coop8_carry_on_triggered if h then pcall(h, args) end end, keep)
        end
    end
    log("hooks: the baby's hold requests, her zones, her sounds")
end
-- Rose's sounds while we carry her: to the friend
local snd_last, snd_quiet = {}, 0
coop8_carry_on_triggered = function(args)
    if coop8_carry_gen ~= GEN or mine == nil or os.clock() < snd_quiet then return end
    local c = sdk.to_managed_object(args[2])
    local go = c and c:call("get_GameObject")
    local name = go and go:call("get_Name")
    if not name or not BABY_SND[name] then return end
    local ri = sdk.to_managed_object(args[4])
    local id = ri and ri:call("get_TriggerId")
    if not id or id == 0 then return end
    local now = os.clock()
    if snd_last[id] and now - snd_last[id] < 0.03 then return end
    snd_last[id] = now
    if coop8_send_event then coop8_send_event(coop8_carry_snd_format(name, id)) H.snd_sent = H.snd_sent + 1 end
end
local trigger_at = nil
for _, m in ipairs(sdk.find_type_definition("app.WwiseContainerApp"):get_methods()) do
    local ps = m:get_param_types()
    if m:get_name() == "trigger" and #ps == 3 and ps[1]:get_name() == "UInt32" and ps[2]:get_full_name() == "via.vec3" then trigger_at = m end
end
-- the friend's Rose made a sound: played with our own game's container of that name, where their Rose is drawn
local function play_friend_snd(name, id)
    if not trigger_at then return end
    local cont = H.conts and H.conts[name]           -- (the whole scene looked through once, not for every sound)
    if not coop8_alive(cont) then cont = nil end
    for _, k in ipairs(cont and {} or scene_all("app.WwiseContainerApp")) do
        local go = safe(k.call, k, "get_GameObject")
        if go and safe(go.call, go, "get_Name") == name then cont = k H.conts = H.conts or {} H.conts[name] = k break end
    end
    if not cont then if not H.no_cont then H.no_cont = true log("no sound container " .. name .. " here: the friend's Rose is silent") end return end
    local pos = nil
    local gtr = B.go and safe(B.go.call, B.go, "get_Transform")
    pos = gtr and safe(gtr.call, gtr, "get_Position")
    if not pos then
        local s = coop8_friend_pos and coop8_friend_pos(os.clock())
        if not s then return end
        pos = Vector3f.new(s.px, s.py + 1.2, s.pz)
    end
    snd_quiet = os.clock() + 0.05
    local ok = pcall(trigger_at.call, trigger_at, cont, id, pos, nil)
    snd_quiet = 0
    if ok then H.snd_played = H.snd_played + 1 else log("the friend's Rose: trigger failed: " .. name .. " " .. tostring(id)) end
end
-- Her zones: ours that went off while we carried her are told; the friend's are switched off here the same way.
local function zones()
    local out = {}
    for _, a in ipairs(scene_all("app.BabyFussyArea")) do
        local go = safe(a.call, a, "get_GameObject")
        local p = go and safe(function() return go:call("get_Transform"):call("get_Position") end)
        if p then out[#out + 1] = { go = go, x = p.x, y = p.y, z = p.z, on = safe(go.call, go, "get_UpdateSelf") == true } end
    end
    return out
end
local zone_seen = {}           -- "x y z" -> was on at our last look
local function zones_look()
    for _, z in ipairs(zones()) do
        local k = coop8_carry_zone_format(z.x, z.y, z.z)
        if zone_seen[k] == true and not z.on and mine ~= nil then
            H.zones_off[k] = true
            log("Rose's zone at" .. k:gsub("^wfussed", "") .. " went off in our game: told")
            if coop8_send_event then coop8_send_event(k) end
        end
        zone_seen[k] = z.on
    end
end
local function zone_off(x, y, z)
    for _, zn in ipairs(zones()) do
        if math.abs(zn.x - x) + math.abs(zn.y - y) + math.abs(zn.z - z) < 0.5 then
            if zn.on then
                pcall(zn.go.call, zn.go, "set_DrawSelf", false) pcall(zn.go.call, zn.go, "set_UpdateSelf", false)
                log(string.format("Rose's zone at %.1f %.1f %.1f switched off: the friend's fired", x, y, z))
            end
            zone_seen[coop8_carry_zone_format(zn.x, zn.y, zn.z)] = false
            return true
        end
    end
    return false
end
local hold_t = -100
local function hold_look(now)
    if now - hold_t < POLL_EVERY then return end
    hold_t = now
    local p = player()
    local pk = p and safe(p.get_address, p)
    if pk ~= H.pk then                      -- another player object (a load): what the game wants is asked again by it
        H.pk, H.wish, H.lent_t, H.hid, H.apart_t = pk, nil, nil, false, nil
        zone_seen, H.zones_off = {}, {}
    end
    if not p or not in_play() then return end
    local here = friend_here()
    if here then H.apart_t = nil elseif not H.apart_t then H.apart_t = now end
    local core = player_core()
    local holding = core ~= nil and safe(core.call, core, "get_isHoldBaby") == true
    local guest = is_guest()
    -- (a guest who joined already carrying her: the game's wish was never seen by the hook)
    if H.wish == nil and holding then H.wish = true end
    if H.wish ~= nil or mine ~= nil then pcall(zones_look) end
    local running = coop8_event_running ~= nil and coop8_event_running(now) == true
    local is_lent = lent(now)
    if H.lent_t and not is_lent then H.lent_t = nil end
    if running and not is_lent then return end               -- (nothing changes hands in the middle of a scene of ours)
    local act, hide = coop8_carry_host_only(guest, here, H.wish, holding, is_lent, H.apart_t and (now - H.apart_t) or 0)
    local u, go = own_baby()
    if act == "take" and core then
        if ask(core, "requestEndHoldBaby") then
            H.took = H.took + 1
            if u then pcall(u.call, u, "endBreath") end
            log("Rose taken out of our arms: only the host carries her")
        end
    elseif act == "give" and core then
        if go then pcall(go.call, go, "set_DrawSelf", true) end
        H.hid = false
        if ask(core, "requestHoldBaby") then H.gave = H.gave + 1 log("Rose given back to our arms (" .. (guest and "the host isn't here" or "not a guest any more") .. ")") end
        return
    end
    if go then
        if hide and safe(go.call, go, "get_DrawSelf") == true then pcall(go.call, go, "set_DrawSelf", false) H.hid = true
        elseif not hide and H.hid then pcall(go.call, go, "set_DrawSelf", true) H.hid = false end
    end
end
-- "Reset scripts": the friend's Rose goes with the old script, and ours, taken while this script ran, comes back to our
-- arms (the new one takes her again when only the host carries her; review 2026-12-21)
pcall(re.on_script_reset, function()
    if coop8_carry_gen ~= GEN then return end
    pcall(destroy)
    if not in_play() then return end
    local _, go = own_baby()
    if go and H.hid then pcall(go.call, go, "set_DrawSelf", true) end
    local core = H.wish == true and player_core()
    if core and safe(core.call, core, "get_isHoldBaby") ~= true then ask(core, "requestHoldBaby") end
end)
-- for the tests and the debug page
function coop8_carry_state()
    local core = player_core()
    local _, go = own_baby()
    local p = go and safe(function() return go:call("get_Transform"):call("get_Position") end)
    local zs = {}
    for _, z in ipairs(zones()) do zs[#zs + 1] = string.format("%.1f:%s", z.z, z.on and "on" or "off") end
    table.sort(zs)
    return { guest = is_guest(), friend = friend_here(), wish = H.wish, holding = core ~= nil and safe(core.call, core, "get_isHoldBaby") == true,
        withheld = withheld_now(), lent = lent(os.clock()), drawn = go and safe(go.call, go, "get_DrawSelf") == true or false,
        x = p and p.x, y = p and p.y, z = p and p.z, took = H.took, gave = H.gave, skipped = H.skipped, zone_skips = H.zone_skips,
        snd_sent = H.snd_sent, snd_played = H.snd_played, zones = table.concat(zs, " "), friend_copy = B.go ~= nil }
end
re.on_frame(function()
    if coop8_carry_gen ~= GEN then return end
    local ok, err = pcall(hold_look, os.clock())
    if not ok and (not coop8_err_new or coop8_err_new("carry hold", err)) then log("hold error: " .. tostring(err)) end
end)
coop8_resync_providers[#coop8_resync_providers + 1] = function()
    if coop8_carry_gen ~= GEN then return nil end
    local out = {}
    for k in pairs(H.zones_off) do out[#out + 1] = k end
    return #out > 0 and out or nil
end
coop8_event_handlers[#coop8_event_handlers + 1] = function(text)
    if coop8_carry_gen ~= GEN then return end
    local n, id = coop8_carry_snd_parse(text)
    if n then local ok, err = pcall(play_friend_snd, n, id) if not ok then log("the friend's Rose's sound: " .. tostring(err)) end return end
    local x, y, z = coop8_carry_zone_parse(text)
    if x then local ok, err = pcall(zone_off, x, y, z) if not ok then log("the friend's zone: " .. tostring(err)) end end
end

log("loaded (generation " .. GEN .. ")")
