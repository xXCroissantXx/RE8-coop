if coop8_ghost_destroy then coop8_ghost_destroy() end
-- coop8_ghost.lua: village-coop (Resident Evil Village co-op), the friend's body.
-- Ported from Molded Together (RE7, MIT, github.com/xXCroissantXx/Re7-MoldedTogether) coop_dummy.lua, with the
-- spawn recipe from EMV Engine (alphazolam/EMV-Engine, MIT). Findings: coop-anything games/resident-evil-village.
--
-- What it does:
--   * sends our player's state to CoopNet.cs (reframework/data/coopnet_tx.txt, "S <sample>" line, ~30 Hz);
--   * reads friend 1's samples from coopnet_rx.txt ("@S1" block) and replays them 0.15 s behind;
--   * shows the friend as a full-body third-person Ethan (Gold Edition meshes, needs third-person mode on),
--     animated with Ethan's own walk / jog / crouch clips chosen from the friend's movement.
--
-- Sample line (CoopNet.cs TryParseLine): seq t px py pz qx qy qz qw bank id frame lookYaw lookPitch
--   bank = stance flags (Molded Together's meaning, so CoopNet's test bot works): bit0 crouch, bit1 walk, bit2 bot
--   id   = chapter in the low byte (unknown on RE8 yet: always 1)
--
-- Rules learned in RE8 (NOTES.md): a spawned skinned body must not be drawn before a clip has posed it (black
-- frame); set mesh parts before the first draw (changing them while drawn blacks the frame for a few seconds).

local GEN = (coop8_ghost_gen or 0) + 1     -- reloading this file retires the previous copy's callbacks
coop8_ghost_gen = GEN

local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local ref_log = log
local function log(msg) if ref_log then pcall(ref_log.info, "[coop8_ghost] " .. tostring(msg)) end end

local DELAY = 0.15         -- seconds behind the friend (Molded Together: 0.15)
local EXTRAP = 0.10        -- longest guess ahead when a packet is late
local HIDE_AFTER = 3.0     -- hide the ghost when nothing arrived for this long
local SEND_HZ = 30
-- Clip choice, from Molded Together's auto_animate (the first port picked a clip every frame from per-frame
-- position deltas and blended over 0.2 frames: the owner saw a very jittery ghost, 2026-11-26).
local BLEND_DIR = 12       -- frames to blend between directions of the same stance (Molded Together)
local BLEND_STANCE = 16    -- frames to blend stand / walk / jog / crouch changes (Molded Together)
local MIN_HOLD = 0.3       -- s a moving clip plays before a direction change (Molded Together)
local DECIDE_EVERY = 0.1   -- s between clip decisions (Molded Together)
local LOOKAHEAD = 0.10     -- velocity from the buffered samples just ahead of the render time
local MOVE_START, MOVE_STOP = 0.45, 0.2   -- m/s: start and stop at different speeds (no toggling)
local JOG_SPEED = 2.2      -- m/s, only when the sender gave no walk/jog flag (Molded Together: 2.2)
-- m/s each clip's feet move at, at playback rate 1 (the ghost's rate = ground speed / ref, so planted feet
-- don't slide). Walk F/B measured on the ghost 2026-11-26 from planted-toe drift (run 34): F 1.21 (slide 0.02),
-- B ~0.57; walk L (run 37, after the L/R fix): ~1.15 (slide -0.23 at ref 1.0); R assumed the same as L.
-- Jog and crouch: estimates until measured.
local REF = {
    walk = { F = 1.21, B = 0.57, L = 1.15, R = 1.15 },
    jog = { F = 3.2, B = 2.0, L = 2.6, R = 2.6 },
    crouch_walk = { F = 0.9, B = 0.6, L = 0.7, R = 0.7 },
}
local RATE_MIN, RATE_MAX = 0.6, 1.6
-- The player's locomotion is one speed-driven node (clip 1, ch01_1000_General_Move), so walk vs jog can't be read
-- from the clip id: the sender decides from its own ground speed.
local SEND_WALK_BELOW = 2.0
-- Rendered position / facing ease toward the replayed sample (absorbs uneven sample timing); jumps above SNAP_DIST snap.
local POS_TAU, ROT_TAU, SNAP_DIST = 0.06, 0.08, 2.0
local F_CROUCH, F_WALK, F_VALID = 1, 2, 4             -- stance flags in the sample's bank field

-- Clips in Ethan's third-person bank (ch01_1000_Hands, bank 0), listed in game 2026-11-26 (coop8_motions.txt).
local CLIP = {
    stand = 10,
    walk = { F = 22, B = 20, R = 21, L = 23 },
    jog = { F = 27, B = 25, R = 26, L = 28 },
    crouch = 12,
    crouch_walk = { F = 42, B = 40, R = 41, L = 43 },
}
local CROUCH_IDS = { [12] = true, [13] = true, [7] = true, [40] = true, [41] = true, [42] = true, [43] = true,
    [45] = true, [46] = true, [47] = true, [48] = true, [92] = true, [93] = true, [2307] = true, [2308] = true }
local WALK_IDS = { [20] = true, [21] = true, [22] = true, [23] = true, [30] = true, [31] = true, [32] = true, [33] = true,
    [2303] = true, [9003] = true, [9010] = true, [9011] = true, [9012] = true, [9013] = true,
    [9020] = true, [9021] = true, [9022] = true, [9023] = true }

local TPS = "_GE/Character/Ch/ch01/1200/"
local PARTS = {   -- root first; the others follow its joints (SameJointsConstraint)
    { "coop8_friend", "1201/ch01_1201_UpperBody" },
    { "coop8_friend_Legs", "1202/ch01_1202_LowerBody" },
    { "coop8_friend_HandR", "1250/ch01_1250_Rhand" },
    { "coop8_friend_HandL", "1260/ch01_1260_LHand" },
    { "coop8_friend_Face", "1220/ch01_1220_Face" },
    { "coop8_friend_Hair", "1240/ch01_1240_Hair" },
}

-- Our player ------------------------------------------------------------------------------------------------
local function get_player()
    local props = safe(sdk.get_managed_singleton, "app.PropsManager")
    return props and safe(props.get_field, props, "<Player>k__BackingField")
end
local function mesh_path(m) return safe(function() return m:call("getMesh"):call("get_ResourcePath") end) end
local function player_is_tps(p)
    local m = safe(p.call, p, "getComponent(System.Type)", sdk.typeof("via.render.Mesh"))
    local path = m and mesh_path(m)
    return path ~= nil and path:find(TPS, 1, true) ~= nil
end
local function meshes_of(root_go)
    local t = {}
    local function visit(go, depth)
        if depth > 3 then return end
        local m = safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.render.Mesh"))
        local p = m and mesh_path(m)
        if p then t[p] = m end
        local ch = safe(function() return go:call("get_Transform"):call("get_Child") end)
        while ch do
            local cg = safe(ch.call, ch, "get_GameObject"); if cg then visit(cg, depth + 1) end
            ch = safe(ch.call, ch, "get_Next")
        end
    end
    visit(root_go, 0)
    return t
end

-- Ghost body ------------------------------------------------------------------------------------------------
local G = { objs = {}, state = "none" }   -- none -> building -> waiting_clip -> ready (shown or hidden)

local function destroy_ghost()
    for _, go in ipairs(G.objs) do pcall(go.call, go, "destroy", go) end
    G.objs, G.root, G.rtr, G.motion, G.layer, G.cur_clip = {}, nil, nil, nil, nil, nil
    G.state, G.shown = "none", false
end
coop8_ghost_destroy = destroy_ghost

local function set_drawn(on)
    if G.shown == on then return end
    for _, go in ipairs(G.objs) do pcall(go.call, go, "set_DrawSelf", on) end
    G.shown = on
end

local function holders(path)
    local r = sdk.create_resource("via.render.MeshResource", path .. ".mesh"); r:add_ref()
    local h = r:create_holder("via.render.MeshResourceHolder"); h:add_ref()
    local mr = sdk.create_resource("via.render.MeshMaterialResource", path .. ".mdf2"); mr:add_ref()
    local mh = mr:create_holder("via.render.MeshMaterialResourceHolder"); mh:add_ref()
    return h, mh
end
local function add(go, tn)
    local c = go:call("createComponent(System.Type)", sdk.typeof(tn))
    if not c then return nil end
    c = c:add_ref(); safe(c.call, c, ".ctor()")
    return c
end
local function sync_parts(player)
    local real = meshes_of(player)
    for _, go in ipairs(G.objs) do
        local m = safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.render.Mesh"))
        local src = m and real[mesh_path(m) or ""]
        if src then
            for _, kind in ipairs({ "Parts", "Materials" }) do
                for i = 0, 255 do
                    local want = safe(src.call, src, "get" .. kind .. "Enable", i)
                    if want == nil then break end
                    if safe(m.call, m, "get" .. kind .. "Enable", i) ~= want then safe(m.call, m, "set" .. kind .. "Enable", i, want) end
                end
            end
        end
    end
end

local function build_ghost(player)
    local folder = player:call("get_Folder")
    local create = sdk.find_type_definition("via.GameObject"):get_method("create(System.String, via.Folder)")
    for i, p in ipairs(PARTS) do
        local go = create:call(nil, p[1], folder)
        if not go then log("build: create failed for " .. p[1]) destroy_ghost() return false end
        go = go:add_ref(); safe(go.call, go, ".ctor")
        safe(go.call, go, "set_DrawSelf", false)
        local m = add(go, "via.render.Mesh")
        local h, mh = holders(TPS .. p[2])
        m:call("setMesh", h); m:call("set_Material", mh)
        safe(m.call, m, "set_DrawDefault", true); safe(m.call, m, "set_DrawShadowCast", true)
        add(go, "via.render.ComputeSkinning")
        safe(go.call, go, "set_UpdateSelf", true)
        G.objs[#G.objs + 1] = go
        if i == 1 then
            G.root, G.rtr = go, go:call("get_Transform")
        else
            local tr = go:call("get_Transform")
            safe(tr.call, tr, "set_Parent", G.rtr)
            safe(tr.call, tr, "set_SameJointsConstraint", true)
        end
    end
    G.shown = false
    -- Animation (Molded Together recipe): constructed TreeLayer, DynamicMotionBank, player's bank + joint map.
    local pm = player:call("getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
    local mo = add(G.root, "via.motion.Motion")
    local tl = sdk.create_instance("via.motion.TreeLayer"):add_ref(); safe(tl.call, tl, ".ctor")
    mo:call("setLayerCount", 1); mo:call("setLayer", 0, tl)
    local db = sdk.create_instance("via.motion.DynamicMotionBank")
    if db then db = db:add_ref(); safe(db.call, db, ".ctor"); safe(mo.call, mo, "setDynamicMotionBankCount", 1); safe(mo.call, mo, "setDynamicMotionBank", 0, db) end
    local bank = pm and pm:call("get_MotionBankAsset")
    if bank then safe(bank.add_ref, bank); mo:call("set_MotionBankAsset", bank) end
    local jm = pm and safe(pm.call, pm, "get_JointMap")
    if jm then safe(jm.add_ref, jm); safe(mo.call, mo, "set_JointMap", jm) end
    safe(mo.call, mo, "setupMotionBank")
    G.motion = mo
    -- Jacket/hood secondary bones (without them the hoodie pokes through the jacket at the waist).
    local pc = player:call("getComponent(System.Type)", sdk.typeof("via.motion.Chain"))
    local chain_asset = pc and safe(pc.call, pc, "get_ChainAsset")
    if chain_asset then
        local c = add(G.root, "via.motion.Chain")
        if c then safe(chain_asset.add_ref, chain_asset); safe(c.call, c, "set_ChainAsset", chain_asset) end
    end
    add(G.root, "via.motion.JointConstraints")
    sync_parts(player)
    for _, m in ipairs(sdk.find_type_definition("via.motion.TreeLayer"):get_methods()) do
        if m:get_name() == "changeMotion" and #(m:get_param_types() or {}) == 6 then G.change = m end
    end
    G.state, G.t_build = "waiting_clip", os.clock()
    log("build: ghost built hidden (" .. #G.objs .. " parts)")
    return true
end

local function play(id, blend)
    if G.cur_clip == id or not G.change then return end
    local layer = safe(G.motion.call, G.motion, "getLayer", 0)
    if not layer then return end
    if G.cur_clip == nil then safe(layer.call, layer, "set_Resource", nil) end
    local ok = pcall(G.change.call, G.change, layer, 0, id, 0.0, G.cur_clip and (blend or BLEND_DIR) or 0.0, 2, 0)
    safe(layer.call, layer, "set_Speed", 1.0)
    if ok then G.cur_clip, G.layer, G.clip_t = id, layer, os.clock() end
end

-- Events (Molded Together's reliable channel): coopnet_ev_out.txt holds "<id>\t<text>" lines with ids always
-- growing; CoopNet.cs sends each once, reliably. Other scripts call coop8_send_event(text) and add a function to
-- coop8_event_handlers to receive the friend's.
coop8_event_handlers = coop8_event_handlers or {}
coop8_ev_out = coop8_ev_out or { seq = (os.time() % 1000000) * 1000, lines = {} }
function coop8_send_event(text)
    local E = coop8_ev_out
    E.seq = E.seq + 1
    E.lines[#E.lines + 1] = E.seq .. "\t" .. text
    while #E.lines > 200 do table.remove(E.lines, 1) end
    fs.write("coopnet_ev_out.txt", table.concat(E.lines, "\n") .. "\n")
    log("sent: " .. text)
end

-- Network files ---------------------------------------------------------------------------------------------
local seq = 0
local last_send = 0
local send_prev, send_speed = nil, 0
local function send_state(player, now)
    if now - last_send < 1.0 / SEND_HZ then return end
    last_send = now
    local tr = player:call("get_Transform")
    local p, q = tr:call("get_Position"), tr:call("get_Rotation")
    if send_prev and now > send_prev.t then
        local v = math.sqrt((p.x - send_prev.x) ^ 2 + (p.z - send_prev.z) ^ 2) / (now - send_prev.t)
        send_speed = send_speed * 0.6 + v * 0.4
    end
    send_prev = { x = p.x, z = p.z, t = now }
    -- Stance: crouch from the clip our body plays (crouch clips are separate ids); walk vs jog from our speed.
    local flags = F_VALID
    local pm = safe(player.call, player, "getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
    local l0 = pm and safe(pm.call, pm, "getLayer", 0)
    local mid = l0 and safe(l0.call, l0, "get_MotionID")
    if mid and CROUCH_IDS[mid] then flags = flags | F_CROUCH
    elseif (mid and WALK_IDS[mid]) or send_speed < SEND_WALK_BELOW then flags = flags | F_WALK end
    seq = seq + 1
    -- "A <n>": the newest received event we've handled (CoopNet drops acknowledged events from coopnet_rx.txt)
    fs.write("coopnet_tx.txt", string.format("S %d %.4f %.4f %.4f %.4f %.5f %.5f %.5f %.5f %d %d %.3f 0 0\nA %d\n",
        seq, now, p.x, p.y, p.z, q.x, q.y, q.z, q.w, flags, 1, now % 1000, coop8_ev_ack or 0))
end

local buf = {}          -- friend samples, oldest first: {seq, t, px..qw, flags, recv}
local last_seq = -1
local last_t = -1e9
local offset = nil      -- local clock minus friend clock (smallest seen = least delayed)
local last_rx_text = nil
local last_arrival = -1e9
local function read_rx(now)
    local text = fs.read("coopnet_rx.txt")
    if text == nil or text == last_rx_text then return end
    last_rx_text = text
    local in_s1, in_v = false, false
    for line in text:gmatch("[^\n]+") do
        if line:sub(1, 1) == "@" then in_s1, in_v = (line == "@S1"), (line == "@V")
        elseif in_v then
            -- "<n>\t<arrival>\t<text>": a reliable event from the friend (Molded Together's channel)
            local n, _, ev = line:match("^(%d+)\t([^\t]*)\t(.*)$")
            n = tonumber(n)
            if n and n > (coop8_ev_ack or 0) then
                coop8_ev_ack = n
                for _, h in ipairs(coop8_event_handlers or {}) do
                    local ok, err = pcall(h, ev)
                    if not ok then log("event handler error: " .. tostring(err)) end
                end
            end
        elseif in_s1 then
            local f = {}
            for w in line:gmatch("%S+") do f[#f + 1] = tonumber(w) end
            -- The friend's counter starts again when their game or script restarts (2026-11-27: after a script
            -- reload every sample was dropped as "old" and the ghost froze, hidden). A big step back in the
            -- counter or in their clock is a restart: start over.
            if #f >= 14 and last_seq >= 0 and (f[1] < last_seq - 300 or f[2] < last_t - 5) then
                last_seq, last_t, buf, offset = -1, -1e9, {}, nil
                log("friend restarted: sample history cleared")
            end
            if #f >= 14 and f[1] > last_seq then
                last_seq, last_t = f[1], f[2]
                local s = { seq = f[1], t = f[2], px = f[3], py = f[4], pz = f[5], qx = f[6], qy = f[7], qz = f[8], qw = f[9],
                    flags = math.floor(f[10]) }
                local o = now - s.t
                if offset == nil or o < offset then offset = o end
                buf[#buf + 1] = s
                last_arrival = now
            end
        end
    end
    while #buf > 60 do table.remove(buf, 1) end
    if offset then offset = offset + 0.001 * (1 / 60) end   -- slow drift up so one fast packet doesn't pin it forever
end

local function nlerp(a, b, k)
    local d = a.qx * b.qx + a.qy * b.qy + a.qz * b.qz + a.qw * b.qw
    local s = d < 0 and -1 or 1
    local x, y, z, w = a.qx + (s * b.qx - a.qx) * k, a.qy + (s * b.qy - a.qy) * k, a.qz + (s * b.qz - a.qz) * k, a.qw + (s * b.qw - a.qw) * k
    local n = math.sqrt(x * x + y * y + z * z + w * w)
    return x / n, y / n, z / n, w / n
end
-- Friend's state at friend-clock time t (interpolated, or extrapolated up to EXTRAP past the newest sample).
local function sample_at(t)
    if #buf == 0 then return nil end
    if #buf == 1 or t <= buf[1].t then local s = buf[1] return s.px, s.py, s.pz, s.qx, s.qy, s.qz, s.qw, s.flags end
    for i = #buf, 2, -1 do
        local a, b = buf[i - 1], buf[i]
        if t >= a.t and t <= b.t then
            local k = (b.t > a.t) and (t - a.t) / (b.t - a.t) or 1
            local qx, qy, qz, qw = nlerp(a, b, k)
            return a.px + (b.px - a.px) * k, a.py + (b.py - a.py) * k, a.pz + (b.pz - a.pz) * k, qx, qy, qz, qw, b.flags
        end
    end
    local a, b = buf[#buf - 1], buf[#buf]
    local dt = math.min(t - b.t, EXTRAP)
    local span = math.max(b.t - a.t, 1e-3)
    return b.px + (b.px - a.px) / span * dt, b.py, b.pz + (b.pz - a.pz) / span * dt, b.qx, b.qy, b.qz, b.qw, b.flags
end

-- Per frame ---------------------------------------------------------------------------------------------------
local prev = nil
local status_t = 0
local now_err_t = -1
re.on_frame(function()
    if coop8_ghost_gen ~= GEN then return end
    local ok, err = pcall(function()
        local now = os.clock()
        local player = get_player()
        if not player then
            if G.state ~= "none" then destroy_ghost() end
            return
        end
        send_state(player, now)
        read_rx(now)

        if G.state == "none" then
            if not player_is_tps(player) then
                if now - status_t > 10 then status_t = now; log("third-person mode is off: the friend's body needs it (Gold Edition)") end
                return
            end
            if #buf > 0 then build_ghost(player) end
            return
        end
        if G.state == "waiting_clip" then
            local active = tonumber(safe(G.motion.call, G.motion, "getActiveMotionBankCount") or 0) or 0
            if active > 0 then
                play(CLIP.stand)
                local endf = G.layer and tonumber(safe(G.layer.call, G.layer, "get_EndFrame") or 0) or 0
                if endf > 0 then G.state = "ready"; log("ghost ready (clip bound)") end
            elseif now - G.t_build > 20 then
                log("animation bank never loaded: removing the ghost"); destroy_ghost()
            end
            return
        end

        -- ready: place and animate
        if offset == nil or now - last_arrival > HIDE_AFTER then set_drawn(false) prev = nil G.smooth = nil return end
        local px, py, pz, qx, qy, qz, qw, flags = sample_at(now - offset - DELAY)
        if not px then return end
        -- ease the rendered pose toward the sample; snap on a big jump (load, teleport) or the first frame
        local S = G.smooth
        local fdt = S and math.max(0, math.min(0.1, now - S.t)) or 0
        if not S or (px - S.x) ^ 2 + (pz - S.z) ^ 2 > SNAP_DIST * SNAP_DIST then
            S = { x = px, y = py, z = pz, qx = qx, qy = qy, qz = qz, qw = qw }
        else
            local kp, kr = 1 - math.exp(-fdt / POS_TAU), 1 - math.exp(-fdt / ROT_TAU)
            S.x, S.y, S.z = S.x + (px - S.x) * kp, S.y + (py - S.y) * kp, S.z + (pz - S.z) * kp
            S.qx, S.qy, S.qz, S.qw = nlerp(S, { qx = qx, qy = qy, qz = qz, qw = qw }, kr)
        end
        S.t, G.smooth = now, S
        G.rtr:call("set_Position", Vector3f.new(S.x, S.y, S.z))
        G.rtr:call("set_Rotation", Quaternion.new(S.qw, S.qx, S.qy, S.qz))   -- REFramework Quaternion.new is (w, x, y, z)
        set_drawn(true)
        -- Clip choice (Molded Together auto_animate), at most every DECIDE_EVERY s.
        if now - (G.decide_t or 0) < DECIDE_EVERY then return end
        G.decide_t = now
        local rt = now - offset - DELAY
        local ax, _, az = sample_at(rt + LOOKAHEAD)
        local bx, _, bz = sample_at(rt + LOOKAHEAD - 0.12)
        local vx, vz = 0, 0
        if ax and bx then vx, vz = (ax - bx) / 0.12, (az - bz) / 0.12 end
        G.speed = (G.speed or 0) * 0.3 + math.sqrt(vx * vx + vz * vz) * 0.7   -- light smoothing
        G.moving = (G.moving and G.speed > MOVE_STOP) or (G.speed > MOVE_START)
        local has = (flags & F_VALID) ~= 0
        local crouch = has and (flags & F_CROUCH) ~= 0
        local stance, want, ref
        if not G.moving then
            stance, want, G.dir = crouch and "crouch" or "stand", crouch and CLIP.crouch or CLIP.stand, nil
        else
            local jog = (has and not crouch and (flags & F_WALK) == 0) or (not has and G.speed > JOG_SPEED)
            -- direction of travel relative to facing: characters face +Z and their right-hand side is -X
            -- (Molded Together's note; v3 used +X as right and played the side-walks mirrored: planted toes slid
            -- ~2 m/s against the travel, run 34)
            local fx, fz = 2 * (qx * qz + qw * qy), 1 - 2 * (qx * qx + qy * qy)
            local rx, rz = -(1 - 2 * (qy * qy + qz * qz)), -(2 * (qx * qz - qw * qy))
            local fwd, side = vx * fx + vz * fz, vx * rx + vz * rz
            local cand = math.abs(fwd) >= math.abs(side) and (fwd >= 0 and "F" or "B") or (side >= 0 and "R" or "L")
            -- near a diagonal keep the current direction unless the new axis clearly wins (25%)
            local old = G.dir
            if old and old ~= cand then
                local old_axis = (old == "F" or old == "B") and math.abs(fwd) or math.abs(side)
                local new_axis = (cand == "F" or cand == "B") and math.abs(fwd) or math.abs(side)
                if new_axis < old_axis * 1.25 then cand = old end
            end
            G.dir = cand
            stance = crouch and "crouch" or (jog and "jog" or "walk")
            local set = crouch and CLIP.crouch_walk or (jog and CLIP.jog or CLIP.walk)
            want, ref = set[cand], (crouch and REF.crouch_walk or (jog and REF.jog or REF.walk))[cand]
        end
        if want ~= G.cur_clip then
            local stance_changed = stance ~= G.stance
            if stance_changed or now - (G.clip_t or 0) >= MIN_HOLD then
                play(want, stance_changed and BLEND_STANCE or BLEND_DIR)
                G.stance = stance
            end
        end
        -- feet speed follows ground speed a little (less sliding), within limits
        if G.layer then
            local rate = (ref and G.moving) and math.max(RATE_MIN, math.min(RATE_MAX, G.speed / ref)) or 1.0
            safe(G.layer.call, G.layer, "set_Speed", rate)
        end
    end)
    if not ok and now_err_t ~= math.floor(os.clock()) then
        now_err_t = math.floor(os.clock())
        log("frame error: " .. tostring(err))
    end
end)

log("loaded (generation " .. GEN .. ")")
