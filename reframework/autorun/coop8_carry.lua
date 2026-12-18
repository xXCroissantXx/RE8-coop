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
    for _, p in ipairs(B.parts or {}) do pcall(p.call, p, "destroy", p) end
    if B.go then pcall(B.go.call, B.go, "destroy", B.go) end
    B.go, B.motion, B.motions, B.posed, B.parts = nil, nil, {}, false, {}
end
C.destroy = destroy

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
local rebuild_t = -100
local function move()
    if B.go and not pcall(B.go.call, B.go, "get_Transform") then
        log("friend's carried object was lost (its folder went away): building it again")
        B.go, B.parts, B.motion, B.motions = nil, {}, nil, {}
    end
    if not B.go and B.info and in_play() and os.clock() - rebuild_t > 2 then
        rebuild_t = os.clock()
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
    ok, err = pcall(move)
    if not ok and (not coop8_err_new or coop8_err_new("carry move", err)) then log("move error: " .. tostring(err)) end
end)
-- The friend's carried object is placed again just before the drawing, from this frame's joint, as their guns are
-- (coop8_weapons' place_on_body: the body is placed before LateUpdateBehavior, and an object set at the end of the frame
-- was drawn the next one, a frame's step behind their hands; review 2026-12-02). Only while shown, under the player it
-- was shown with (a load's new player: the old one's objects are gone), in play.
re.on_pre_application_entry("PrepareRendering", function()
    if coop8_carry_gen ~= GEN or not (B.go and B.shown_pk and B.info) then return end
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
end)

coop8_resync_providers = coop8_resync_providers or {}
coop8_resync_providers[#coop8_resync_providers + 1] = function()
    if coop8_carry_gen ~= GEN then return nil end
    return { "wcarry " .. (read_mine() or "-") }
end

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

log("loaded (generation " .. GEN .. ")")
