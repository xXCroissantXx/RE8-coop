-- coop8_stage.lua: village-coop's co-op lobby scene (2026-12-21). While the co-op lobby page shows (the main menu's
-- Co-op page in a session; the game's own main menu stays as it is), everyone in the session stands in the castle's
-- main hall (coop8_lobbyscene.lua loads it; by the menu's path where it can't) as their character (COOP8_LOOKS, coop8_ghost.lua), playing the stand clip, side by side and facing the camera,
-- which this script holds on them while they show (the menu's own camera looks up at the scarecrow, bots 2026-12-21:
-- anyone on the ground was out of view); over each head, their name, Ready and view (coop8_stage_tags, below).
-- The tags' words are drawn with REFramework's font (as coop8_marker.lua's names; the menu's own font would need a
-- via.gui.Text, not tried: the words read fine and the font isn't ours to ship); the view icons are the game's own GUI
-- pictures (dev/make_view_icons.py draws them).
--
-- Found on bot B (2026-12-21):
--   * at the main menu no character's files are loaded, Ethan's third-person ones included: a body built at once had
--     no joints and its clip never bound (EndFrame 0). The files are asked for first (held), and a body is built once
--     a fresh object with each of its meshes has joints (coop8_ghost.lua's probe), LOOK_WAIT s at most, then it stands
--     as Ethan. Never more than one character's files asked for per ASK_EVERY s (thousands at once stalled the loader);
--   * the menu's Ethan, pl9000, is in the MainMenu folder at the camera's place; the bodies are made in that folder;
--   * TreeLayer.changeMotion(bank 0, clip 10 = stand, frame 0.0, blend 0.0, 2, 0) binds a frame or two after the
--     bank is set up: asked again until EndFrame > 0, the body hidden until then (no bind pose seen).
--   * more than standing (owner 2026-12-21: "is there any idle animation you can add to the characters to make them
--     feel more alive", then of the clips tried on bot B: "The shiver animation and looking at hand animations look
--     like good ones to play randomly"). The player's banks have the story's first-person reactions as whole-body
--     clips: Ethan's (Heisenberg plays Ethan's) has 9080 General_1040_Stage_Reaction_Cold (the shiver, 550 frames)
--     and 1010 ..._Dollhouse_A (the look at the hands, 235); Rose's has 1010 only; Chris's neither, and of his three
--     8670 ..._Shake_A (a shift of weight, 168) is the calm one (8590 covers his face, 8523 starts): his only
--     because he has neither of the owner's two (Ethan's bank has 8670 as well and doesn't use it). A body plays
--     the ones its own bank lists (read from the bank: a clip it hasn't is never asked for), one body at a time,
--     blended in and out of the stand loop over BLEND frames; a one-shot clip stops on its last frame, so the stand
--     loop is asked for again just before it. A body's stand loop starts at the frame furthest from where the
--     others' loops are just then (a fixed offset per slot cancelled against the second between two builds: 73
--     frames on, 60 later, 13 apart).
--
-- For the other scripts and the tests:
--   coop8_stage_bodies()         { { id, look, built, root, endf, pos, frame, shown, state, clip, gestures,
--                                gesture_t } } by slot (state "stand" / "gesture"; clip = what its layer plays)
--   coop8_stage_gesture(i, clip)  (tests) slot i plays that gesture now: false if it hasn't it or one is playing
--   coop8_stage_idle_every       (tests) { min, max } s between a body's gestures, for bodies built after it is set
--   coop8_stage_clear()          every body and its files gone, the camera given back
--   coop8_stage_tags()           { { id, slot, name, status, view, x, y, icon_shown, icon_at } } as drawn this frame
--                                (screen px; icon_at = { x, y, size } in the menu GUI's 1920x1080)
--   coop8_stage_pointer_fake     (tests) { x, y, down } in the menu GUI's 1920x1080 instead of the mouse
--   coop8_stage_tag_text(row)    name (cleaned, 32 characters at most), status (Host / Ready / Not ready / nil)
--   coop8_stage_slot_pos(i, n)   where slot i of n stands (Vector3f) and the way it faces (yaw, radians)
--   coop8_stage_wanted(s, shown)  who stands: session s's members while the lobby page shows, else nobody
--   coop8_stage_fake_members     (bot tests) rows as coop8_session().members_list's: stand in for the session
--   coop8_stage_tune             (dev) a table overriding TUNE's values; look_yaw, look_pitch turn the camera alone

local GEN = (coop8_stage_gen or 0) + 1
coop8_stage_gen = GEN
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local ref_log = log
local function log(msg) if ref_log then pcall(ref_log.info, "[coop8_stage] " .. tostring(msg)) end end

local LOOK_WAIT = 10                -- s for a character's files to load, then Ethan
local ASK_EVERY = 1.0               -- s between two characters' files asked for
local PROBE_EVERY = 0.25            -- s between looks at whether a character's files have loaded
local CLIP_STAND = 10
local GESTURES = { 9080, 1010 }         -- the shiver, the look at the hands (the owner's two; see the top)
local GESTURES_ELSE = { 8670 }          -- the shift of weight: for a character with neither (Chris)
local BLEND = 20.0                      -- frames a gesture blends in and out over
local STAND_LEN = 290.0                 -- the stand loop's frames (every character's)
local EVERY = { min = 9.0, max = 22.0 } -- s between two gestures of one body
local GESTURE_GAP = 2.5                 -- s after anyone's gesture before the next one
local GESTURE_MAX = 15.0                -- s: a gesture that never ends is stood out of
local MAX_BODIES = 4
local TAG_UP = 1.84                     -- m over a body's feet its name stands (scaled characters: their scale; a look's own: tall)
-- The lobby's view (bot B 2026-12-21, by screenshots): the snowy path by the fence, oz m further along +z than the
-- menu's own place (the menu Ethan's; ox along +x), a part of the scene the game built to be seen. The camera there,
-- cam_up over that place's height, turned to cam_yaw (degrees; 0 = looking along -z) and cam_pitch (negative: down);
-- the bodies dist m ahead (dist_more further per body over two), their middle lateral m to the right of the view's
-- centre (the lobby's column is on the left; lateral_more per body over two), spacing m apart, their feet dy m under
-- that place's height at dist 3 (the path climbs ahead: rise m per m) where the ground can't be found; on the
-- ground, sink m into its snow, where it can (coop8_stage_ground). coop8_stage_tune for trying others.
-- (Before: at the menu's own place, everyone stood waist-deep in the tall grass. Turned 30 degrees the other way the
-- view had the scene's unbuilt back, its textures missing: owner 2026-12-21.)
local TUNE = { ox = 0.0, oz = 7.0, cam_up = 0.8, cam_yaw = -180.0, cam_pitch = -5.0, fov = 50.0, dist = 3.0, dist_more = 0.4,
    lateral = 0.85, lateral_more = -0.05, spacing = 0.9, dy = -0.78, rise = 0.13, sink = -0.02 }
-- Staggered, not in one line (owner 2026-12-22): slot i stands BACK[i] m behind that distance. Nobody nearer than it, or
-- a tall one's head would leave the picture; further back they stand wider, so all stay evenly apart as seen.
local BACK = { 0.0, 0.65, 0.15, 0.6 }      -- (the 4th not further: the hall is dark there, Chris was lost in it)
-- The castle's main hall instead, once coop8_lobbyscene.lua has it loaded (owner 2026-12-21: flat ground, the
-- castle's main room): its place has the same values, and where it is (x, y, z). The path above is what shows where
-- the hall can't be loaded.
local function hall() return coop8_lobbyscene_place and safe(coop8_lobbyscene_place) or nil end
local function tune(k)
    local t = coop8_stage_tune
    if type(t) == "table" and t[k] ~= nil then return t[k] end
    local h = hall()
    if h and h[k] ~= nil then return h[k] end
    return TUNE[k]
end

local ETHAN_DIR = "_GE/Character/Ch/ch01/1200/"
local ETHAN = { key = "ethan", name = "Ethan", dir = ETHAN_DIR,
    parts = { "1201/ch01_1201_UpperBody", "1202/ch01_1202_LowerBody", "1250/ch01_1250_Rhand", "1260/ch01_1260_LHand",
        "1220/ch01_1220_Face", "1240/ch01_1240_Hair" },
    chain = ETHAN_DIR .. "1200/ch01_1200.chain", jcns = { "Character/Ch/ch01/0000/ch01_0000.jcns" },
    off = { [1] = { 3, 4, 6, 10 }, [2] = { 4, 5, 6 }, [4] = { 0, 2, 3 } } }   -- (third-person Ethan's parts switched off, coop8_ghost.lua)
local ETHAN_BANK = "_GE/Character/Ch/Animation/ch01_1000/motbank/ch01_1000Bank.motbank"
local ETHAN_JMAP = "_GE/Character/Ch/Animation/ch01_1000/pl0000_JointMap.jmap"
local JC_TWIST = "Character/Ch/common/jointConstraints/human_joints_twist.jcns"
local JC_MUSCLE = "Character/Ch/common/jointConstraints/muscle_joints_default.jcns"

local S = coop8_stage_data or {}
coop8_stage_data = S
S.bodies = S.bodies or {}           -- by slot: { id, key, objs, root, rtr, layer, pos, rot, lift, state, ... }
S.files = S.files or {}             -- by look key: { res = {resources}, t0, ok, failed }
S.cam = S.cam or nil                -- the menu camera as it was: { pos, rot, fov }

-- The looks --------------------------------------------------------------------------------------------------------
local function look_of(key)
    local c = coop8_look_by_key and coop8_look_by_key(key) or nil
    if not c or not c.parts then return ETHAN end
    return c
end

-- how it stands here: { bank, id, clip, scale, lift } (COOP8_LOOKS' lobby and real)
local function stand_of(c)
    local l = c.lobby
    if l then return l end
    local scale, lift = 1.0, 0
    if coop8_look_size then scale, lift = coop8_look_size(c, coop8_lobby_game ~= nil and coop8_lobby_game().kind == "merc") end
    return { id = 0, clip = CLIP_STAND, scale = scale, lift = lift }
end

-- The weapons (owner 2026-12-22: "for the mercenaries lobby they can be posed with their weapons kits"): in a lobby set
-- to The Mercenaries each character holds the weapon they start the mode with. How they hold it is that weapon's own
-- idle, on a second layer over the stand (the upper body, JointMaskID 50, as on the friend's body); the weapon's model
-- hangs from the hand's weapon joint where the game has it (the friend's "wequip" lines, bots 2026-12-22).
--   type, clip   the weapon's clips (Motion.TargetBankType) and its hold; bank: the character's own bank for them
--   mesh, off    the model, and its parts the game has off (upgrades)
--   joint, pos, rot (x, y, z, w)   where it hangs
--   moves        { bank, joint map, clip }: a model with moving parts shows only once a clip of its own holds them
local HAND = { -0.0814, -0.0371, 0.0164 }
local KITS = {
    ethan = { type = 100, clip = 2001, mesh = "Character/It/it02/000/it02_000_Handgun_01", off = { 2, 3, 5, 12 },
        moves = { "Character/It/Animation/it02_000/motbank/ri3046.motbank", "Character/It/Animation/it02_000/ri3046.jmap", 5 },
        joint = "R_Wep", pos = HAND, rot = { -0.59472, 0.46465, 0.36686, -0.54390 } },
    chris = { type = 120, clip = 2001, mesh = "Character/It/it02/065/it02_065_Machinegun_HoundWolf01", off = {},
        joint = "R_Wep", pos = { -0.0736, -0.0295, 0.0208 }, rot = { 0.50906, -0.49200, -0.39528, 0.58528 } },
    heisenberg = { type = 400, clip = 2001, bank = "_GE/Character/Ch/Animation/ch01_4000/motbank/ch01_4000Bank.motbank",
        mesh = "_GE/Character/It/it01/111/it01_111_Blunt_HeisenbergHammer", off = {},
        joint = "R_Wep", pos = { 0, 0, 0 }, rot = { 0, 0, 0, 1 } },
}
for _, k in ipairs({ "chris_coat", "chris_gear", "chris_nv" }) do KITS[k] = KITS.chris end
coop8_stage_kits = KITS
local KIT_ROOM = 0.12               -- m more between two bodies with weapons (Heisenberg's hammer by Chris's rifle)
local function merc() return coop8_lobby_game ~= nil and coop8_lobby_game().kind == "merc" end
local function kit_of(c) return merc() and KITS[c.key] or nil end

-- Objects ----------------------------------------------------------------------------------------------------------
local go_create = nil
local function new_object(name, folder)
    go_create = go_create or sdk.find_type_definition("via.GameObject"):get_method("create(System.String, via.Folder)")
    local ok, go = pcall(go_create.call, go_create, nil, name, folder)
    if not ok or not go then return nil end
    go = safe(go.add_ref, go)
    if go then safe(go.call, go, ".ctor") end
    return go
end
local function add(go, tn)
    local c = safe(go.call, go, "createComponent(System.Type)", sdk.typeof(tn))
    if not c then return nil end
    c = c:add_ref(); safe(c.call, c, ".ctor()")
    return c
end
local function holder(rtype, htype, path)
    local r = safe(sdk.create_resource, rtype, path)
    if not r then return nil end
    r:add_ref()
    local h = safe(r.create_holder, r, htype)
    if h then h:add_ref() end
    return h
end
local function destroy_body(b)
    for _, go in ipairs(b and b.objs or {}) do if coop8_alive(go) then pcall(go.call, go, "destroy", go) end end
    if b then b.objs, b.root, b.rtr, b.layer = {}, nil, nil, nil end
end

-- The menu's scene ----------------------------------------------------------------------------------------------
local menu_t, menu_folder = -100, nil
local function menu_scene_folder(now)
    if now - menu_t < 1.0 and now >= menu_t then return menu_folder end
    menu_t, menu_folder = now, nil
    if coop8_in_play and coop8_in_play() then return nil end
    local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
    if stm and safe(stm.call, stm, "get_isRunningTransition") == true then return nil end
    local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    local pl = sc and safe(sc.call, sc, "findGameObject(System.String)", "pl9000")
    local f = pl and safe(pl.call, pl, "get_Folder")
    local path = f and safe(f.call, f, "get_Path")
    if type(path) == "string" and path:find("^MainMenu") then menu_folder = f end
    return menu_folder
end

-- Who stands: a session's members, only while the co-op lobby page shows (owner 2026-12-21: the game's own main menu
-- stays as it is, session or not); or the tests' rows. (A test's stand-in session is left alone.)
function coop8_stage_wanted(s, lobby_shown)
    if not lobby_shown or not s or (s.state ~= "hosting" and s.state ~= "joined") then return {} end
    local list = s.members_list or {}
    if #list == 0 then return { { id = "me", look = coop8_lobby_look and coop8_lobby_look() or coop8_my_look, me = true, host = s.state == "hosting" } } end
    -- (Shadows of Rose: everybody plays as her)
    if coop8_lobby_game and coop8_lobby_game().kind == "rose" then
        local out = {}
        for i, m in ipairs(list) do
            out[i] = {}
            for k, v in pairs(m) do out[i][k] = v end
            out[i].look = "rose"
        end
        return out
    end
    return list
end
local function members()
    if type(coop8_stage_fake_members) == "table" then return coop8_stage_fake_members end
    if type(coop8_session_fake) == "table" or not coop8_session then return {} end
    return coop8_stage_wanted(coop8_session(), coop8_gamemenu_lobby_shown ~= nil and coop8_gamemenu_lobby_shown() == true)
end

-- Files: asked for and held; loaded once a fresh object with each mesh has joints ----------------------------------
local function mesh_loaded(path, folder)
    local go = new_object("coop8_stage_probe", folder)
    if not go then return false end
    local n = 0
    pcall(function()
        go:call("set_DrawSelf", false)
        local m = go:call("createComponent(System.Type)", sdk.typeof("via.render.Mesh"))
        m:call("setMesh", sdk.create_resource("via.render.MeshResource", path .. ".mesh"):create_holder("via.render.MeshResourceHolder"))
        local js = go:call("get_Transform"):call("get_Joints")
        n = js and #coop8_elements(js) or 0
    end)
    pcall(go.call, go, "destroy", go)
    return n > 0
end
local function ask_files(c, now)
    local F = { res = {}, t0 = now, probe_t = 0 }
    local function ask(rtype, path)
        local r = safe(sdk.create_resource, rtype, path)
        if r then pcall(r.add_ref, r) F.res[#F.res + 1] = r end
    end
    for _, p in ipairs(c.parts) do
        ask("via.render.MeshResource", c.dir .. p .. ".mesh")
        ask("via.render.MeshMaterialResource", c.dir .. p .. ".mdf2")
    end
    if c.chain then ask("via.motion.ChainResource", c.chain) end
    for _, p in ipairs(c.jcns or {}) do ask("via.motion.JointConstraintsResource", p) end
    if c.facial then ask("via.motion.MotionBankResource", c.facial[2]) end
    ask("via.motion.MotionBankResource", c.lobby and c.lobby.bank or c.bank or ETHAN_BANK)
    local kit = kit_of(c)
    if kit then
        ask("via.render.MeshResource", kit.mesh .. ".mesh") ask("via.render.MeshMaterialResource", kit.mesh .. ".mdf2")
        if kit.bank then ask("via.motion.MotionBankResource", kit.bank) end
        if kit.moves then ask("via.motion.MotionBankResource", kit.moves[1]) ask("via.motion.JointMapResource", kit.moves[2]) end
    end
    ask("via.motion.JointMapResource", ETHAN_JMAP)
    S.files[c.key] = F
    S.ask_t = now
    log("files asked for: " .. c.name)
    return F
end
local function release_files()
    for _, F in pairs(S.files) do for _, r in ipairs(F.res or {}) do pcall(r.release, r) end end
    S.files = {}
end
-- "ok", "wait" or "failed" for a look's files (asked for here when it's their turn)
local function files_state(c, folder, now)
    local F = S.files[c.key]
    if not F then
        if S.ask_t and now - S.ask_t < ASK_EVERY and now >= S.ask_t then return "wait" end
        F = ask_files(c, now)
    end
    if F.ok then return "ok" end
    if F.failed then return "failed" end
    if now < F.probe_t then return "wait" end
    F.probe_t = now + PROBE_EVERY
    for _, p in ipairs(c.parts) do
        if not mesh_loaded(c.dir .. p, folder) then
            if now - F.t0 > LOOK_WAIT or now < F.t0 then
                F.failed = true
                log(c.name .. "'s files didn't load in " .. LOOK_WAIT .. " s (" .. p .. ")")
                return "failed"
            end
            return "wait"
        end
    end
    F.ok = true
    log(string.format("%s's files loaded in %.1f s", c.name, now - F.t0))
    return "ok"
end

-- A body ------------------------------------------------------------------------------------------------------------
local CHANGE6 = nil
local function change6()
    if not CHANGE6 then
        for _, m in ipairs(sdk.find_type_definition("via.motion.TreeLayer"):get_methods()) do
            if m:get_name() == "changeMotion" and #(m:get_param_types() or {}) == 6 then CHANGE6 = m end
        end
    end
    return CHANGE6
end
-- the gestures a body's own bank lists (GESTURES' order), by its look (one read per character)
local INFO_BY_INDEX = nil
local function gestures_of(mo, key, armed)          -- (armed: only the shift of weight, the hands stay on the weapon)
    if armed then key = key .. " (armed)" end
    S.gestures = S.gestures or {}
    if S.gestures[key] then return S.gestures[key] end
    if not INFO_BY_INDEX then
        for _, m in ipairs(sdk.find_type_definition("via.motion.Motion"):get_methods()) do
            if m:get_name() == "getMotionInfoByIndex" and #(m:get_param_types() or {}) == 3 then INFO_BY_INDEX = m end
        end
    end
    local n = tonumber(safe(mo.call, mo, "getMotionCount", 0) or 0) or 0
    if not INFO_BY_INDEX or n <= 0 then return {} end           -- (not cached: the bank may not be in yet)
    local has = {}
    local info = sdk.create_instance("via.motion.MotionInfo"):add_ref()
    safe(info.call, info, ".ctor")
    for i = 0, n - 1 do
        if pcall(INFO_BY_INDEX.call, INFO_BY_INDEX, mo, 0, i, info) then
            local id = safe(info.call, info, "get_MotionID")
            if id then has[id] = true end
        end
    end
    local out = {}
    for _, id in ipairs(armed and {} or GESTURES) do if has[id] then out[#out + 1] = id end end
    if #out == 0 then for _, id in ipairs(GESTURES_ELSE) do if has[id] then out[#out + 1] = id end end end
    S.gestures[key] = out
    log(key .. "'s gestures: " .. (#out > 0 and table.concat(out, ", ") or "none"))
    return out
end
local function new_layer(mo, bank)
    local tl = sdk.create_instance("via.motion.TreeLayer"):add_ref(); safe(tl.call, tl, ".ctor")
    safe(mo.call, mo, "setLayerCount", 1); safe(mo.call, mo, "setLayer", 0, tl)
    local db = sdk.create_instance("via.motion.DynamicMotionBank")
    if db then db = db:add_ref(); safe(db.call, db, ".ctor"); safe(mo.call, mo, "setDynamicMotionBankCount", 1); safe(mo.call, mo, "setDynamicMotionBank", 0, db) end
    if bank then safe(mo.call, mo, "set_MotionBankAsset", bank) end
    return tl
end
-- the weapon's model on the body, and the layer that holds it (kit_step binds its clip once the body stands)
local function build_kit(b, kit, slot, folder)
    b.kit = nil
    if not (kit and b.mo and b.rtr) then return end
    local go = new_object("coop8_stage_" .. slot .. "_weapon", folder)
    if not go then return end
    b.objs[#b.objs + 1] = go
    safe(go.call, go, "set_DrawSelf", false)
    local m = add(go, "via.render.Mesh")
    if m then
        safe(m.call, m, "setMesh", holder("via.render.MeshResource", "via.render.MeshResourceHolder", kit.mesh .. ".mesh"))
        safe(m.call, m, "set_Material", holder("via.render.MeshMaterialResource", "via.render.MeshMaterialResourceHolder", kit.mesh .. ".mdf2"))
        safe(m.call, m, "set_DrawDefault", true); safe(m.call, m, "set_DrawShadowCast", true)
        for _, k in ipairs(kit.off or {}) do safe(m.call, m, "setPartsEnable", k, false) end
    end
    local wmo, wl = add(go, "via.motion.Motion"), nil     -- (a weapon is a skinned model: it doesn't show without these two)
    if wmo and kit.moves then
        wl = new_layer(wmo, holder("via.motion.MotionBankResource", "via.motion.MotionBankResourceHolder", kit.moves[1]))
        safe(wmo.call, wmo, "set_JointMap", holder("via.motion.JointMapResource", "via.motion.JointMapResourceHolder", kit.moves[2]))
        safe(wmo.call, wmo, "setupMotionBank")
    end
    add(go, "via.render.ComputeSkinning")
    safe(go.call, go, "set_UpdateSelf", true)
    local tr = go:call("get_Transform")
    safe(tr.call, tr, "set_Parent", b.rtr)
    safe(tr.call, tr, "set_ParentJoint", kit.joint)
    safe(tr.call, tr, "set_LocalPosition", Vector3f.new(kit.pos[1], kit.pos[2], kit.pos[3]))
    safe(tr.call, tr, "set_LocalRotation", Quaternion.new(kit.rot[4], kit.rot[1], kit.rot[2], kit.rot[3]))
    local tl = sdk.create_instance("via.motion.TreeLayer"):add_ref(); safe(tl.call, tl, ".ctor")
    safe(b.mo.call, b.mo, "setLayerCount", 2); safe(b.mo.call, b.mo, "setLayer", 1, tl)
    safe(tl.call, tl, "set_JointMaskID", 50); safe(tl.call, tl, "set_BaseLayerNo", 0); safe(tl.call, tl, "set_BlendRate", 0.0)
    b.kit = { go = go, own = wl, own_clip = kit.moves and kit.moves[3], own_tries = 0, layer = tl, type = kit.type, clip = kit.clip, tries = 0 }
end
local function build_body(b, c, slot, folder)
    destroy_body(b)
    local st, kit = stand_of(c), kit_of(c)
    b.objs = {}
    for i, p in ipairs(c.parts) do
        local go = new_object(i == 1 and ("coop8_stage_" .. slot) or ("coop8_stage_" .. slot .. "_" .. p:match("[^/]+$")), folder)
        if not go then destroy_body(b) return false end
        b.objs[#b.objs + 1] = go
        safe(go.call, go, "set_DrawSelf", false)
        local m = add(go, "via.render.Mesh")
        if m then
            safe(m.call, m, "setMesh", holder("via.render.MeshResource", "via.render.MeshResourceHolder", c.dir .. p .. ".mesh"))
            safe(m.call, m, "set_Material", holder("via.render.MeshMaterialResource", "via.render.MeshMaterialResourceHolder", c.dir .. p .. ".mdf2"))
            safe(m.call, m, "set_DrawDefault", true); safe(m.call, m, "set_DrawShadowCast", true)
            for _, k in ipairs(c.off and c.off[i] or {}) do safe(m.call, m, "setPartsEnable", k, false) end
        end
        add(go, "via.render.ComputeSkinning")
        safe(go.call, go, "set_UpdateSelf", true)
        local tr = go:call("get_Transform")
        if i == 1 then
            b.root, b.rtr = go, tr
            local sc = st.scale
            if sc ~= 1.0 then safe(tr.call, tr, "set_LocalScale", Vector3f.new(sc, sc, sc)) end
        else
            safe(tr.call, tr, "set_Parent", b.rtr)
            safe(tr.call, tr, "set_SameJointsConstraint", true)
        end
    end
    local mo = add(b.root, "via.motion.Motion")
    b.mo = mo
    b.layer = mo and new_layer(mo, holder("via.motion.MotionBankResource", "via.motion.MotionBankResourceHolder", kit and kit.bank or st.bank or c.bank or ETHAN_BANK))
    if mo then
        safe(mo.call, mo, "set_JointMap", holder("via.motion.JointMapResource", "via.motion.JointMapResourceHolder", ETHAN_JMAP))
        safe(mo.call, mo, "setupMotionBank")
    end
    build_kit(b, kit, slot, folder)
    b.kit_def = kit
    -- secondary bones (hair, jacket) and the twist / muscle joints, as the friend's body has them
    if c.chain then
        local ch = add(b.root, "via.motion.Chain")
        if ch then safe(ch.call, ch, "set_ChainAsset", holder("via.motion.ChainResource", "via.motion.ChainResourceHolder", c.chain)) end
    end
    local jc = add(b.root, "via.motion.JointConstraints")
    if jc then
        local files = { JC_TWIST }
        for _, p in ipairs(c.jcns or {}) do files[#files + 1] = p end
        files[#files + 1] = JC_MUSCLE
        local layers = {}
        for _, p in ipairs(files) do
            local h = holder("via.motion.JointConstraintsResource", "via.motion.JointConstraintsResourceHolder", p)
            local l = h and sdk.create_instance("via.motion.JointConstraintsLayer")
            if l then l = l:add_ref(); safe(l.call, l, ".ctor"); safe(l.call, l, "set_JointConstraintsAsset", h); layers[#layers + 1] = l end
        end
        safe(jc.call, jc, "setLayerCount", #layers)
        for i, l in ipairs(layers) do safe(jc.call, jc, "setLayer", i - 1, l) end
    end
    -- a character's face plays its own facial idle (blinks), once its bank binds
    b.face = nil
    local fgo = c.facial and b.objs[c.facial[1]]
    local fmo = fgo and add(fgo, "via.motion.Motion")
    if fmo then
        b.face = { layer = new_layer(fmo, holder("via.motion.MotionBankResource", "via.motion.MotionBankResourceHolder", c.facial[2])) }
        safe(fmo.call, fmo, "setupMotionBank")
    end
    b.hair = c.hair and b.objs[c.hair[1]] and { go = b.objs[c.hair[1]], rgb = c.hair[2], vars = c.hair[3] } or nil
    b.key, b.lift, b.state, b.t_build, b.tries, b.shown = c.key, st.lift, "clip", os.clock(), 0, false
    b.stand_id, b.stand_clip, b.scale = st.id, st.clip, st.scale
    b.tall = c.tall or st.lift + TAG_UP * b.scale
    log("body " .. slot .. " built as " .. c.name)
    return true
end
-- a character's hair colour (COOP8_LOOKS hair) once its material has loaded
local function tint_hair(h, now)
    if not h or h.done or now < (h.next_t or 0) then return end
    h.next_t, h.tries = now + 0.5, (h.tries or 0) + 1
    local m = safe(h.go.call, h.go, "getComponent(System.Type)", sdk.typeof("via.render.Mesh"))
    local n = 0
    if m and safe(m.call, m, "get_MaterialReady") == true then
        local col = Vector4f.new(h.rgb[1], h.rgb[2], h.rgb[3], 1.0)
        for i = 0, (safe(m.call, m, "get_MaterialNum") or 0) - 1 do
            if (safe(m.call, m, "getMaterialName", i) or ""):find("Hair") then
                for k = 0, (safe(m.call, m, "getMaterialVariableNum", i) or 0) - 1 do
                    local vn = safe(m.call, m, "getMaterialVariableName", i, k)
                    if vn == "BaseColor" and pcall(m.call, m, "setMaterialFloat4", i, k, col) then n = n + 1
                    elseif vn and h.vars and h.vars[vn] then pcall(m.call, m, "setMaterialFloat", i, k, h.vars[vn] + 0.0) end
                end
            end
        end
    end
    if n > 0 or h.tries > 20 then h.done = true end
end
local function bind_clip(layer, bank, clip, start)
    local endf = tonumber(safe(layer.call, layer, "get_EndFrame") or 0) or 0
    if endf > 0 then return endf end
    if change6() then pcall(CHANGE6.call, CHANGE6, layer, bank, clip, (start or 0) + 0.0, 0.0, 2, 0) end
    safe(layer.call, layer, "set_Speed", 1.0)
    return 0
end
-- where a new body's stand loop starts: of eight places round the loop, the one furthest from the others' frames
local function stand_start(b)
    local best, best_d = 0.0, -1
    for k = 0, 7 do
        local f = k * STAND_LEN / 8
        local d = STAND_LEN
        for _, o in pairs(S.bodies) do
            if o ~= b and o.layer and o.state == "stand" and o.stand_id == 0 then
                local x = math.abs((tonumber(safe(o.layer.call, o.layer, "get_Frame") or 0) or 0) - f) % STAND_LEN
                d = math.min(d, x, STAND_LEN - x)
            end
        end
        if d > best_d then best, best_d = f, d end
    end
    return best
end
-- Gestures (see the top) --------------------------------------------------------------------------------------------
local function next_gesture_at(now)
    local e = type(coop8_stage_idle_every) == "table" and coop8_stage_idle_every or EVERY
    return now + e.min + math.random() * math.max(0, e.max - e.min)
end
local function gesturing()
    for _, b in pairs(S.bodies) do if b.state == "gesture" then return true end end
    return false
end
local function start_gesture(b, clip, now)
    if b.state ~= "stand" or not b.layer or gesturing() or not change6() then return false end
    local mine = false
    for _, id in ipairs(b.gestures or {}) do if id == clip then mine = true end end
    if not mine then return false end
    if not pcall(CHANGE6.call, CHANGE6, b.layer, 0, clip, 0.0, BLEND, 2, 0) then return false end
    b.state, b.gesture, b.gesture_t = "gesture", clip, now
    return true
end
local function stand_again(b, now)
    if change6() then pcall(CHANGE6.call, CHANGE6, b.layer, 0, CLIP_STAND, 0.0, BLEND, 2, 0) end
    b.state, b.last_gesture, b.gesture = "stand", b.gesture, nil
    b.next_gesture = next_gesture_at(now)
    S.gesture_end = now
end
local function gestures_step(b, slot, now)
    if b.state == "gesture" then
        local id = safe(b.layer.call, b.layer, "get_MotionID")
        local endf = tonumber(safe(b.layer.call, b.layer, "get_EndFrame") or 0) or 0
        local frame = tonumber(safe(b.layer.call, b.layer, "get_Frame") or 0) or 0
        if id == b.gesture and endf > 0 then
            if frame >= endf - BLEND - 1 or now - b.gesture_t > GESTURE_MAX then stand_again(b, now) end
        elseif now - b.gesture_t > 0.75 then             -- (it never bound: not asked for again)
            log("body " .. slot .. ": gesture " .. tostring(b.gesture) .. " didn't play (" .. tostring(id) .. ", end " .. endf .. ")")
            for i, g in ipairs(b.gestures) do if g == b.gesture then table.remove(b.gestures, i) break end end
            stand_again(b, now)
        end
    elseif b.state == "stand" and b.gestures and #b.gestures > 0 and not b.next_gesture then
        b.next_gesture = next_gesture_at(now)
    end
end
-- the next one: of the standing bodies whose wait is over, the one waiting longest (taken by slot, the first slot's
-- short waits kept the others from ever having a turn: bot B, the test's waits)
local function gesture_turn(now)
    if gesturing() or now - (S.gesture_end or -100) < GESTURE_GAP then return end
    local b = nil
    for _, o in pairs(S.bodies) do
        if o.state == "stand" and o.layer and o.next_gesture and now >= o.next_gesture and #(o.gestures or {}) > 0
            and (not b or o.next_gesture < b.next_gesture) then b = o end
    end
    if not b then return end
    local from = {}                  -- (not the same one twice running, when it has another)
    for _, g in ipairs(b.gestures) do if g ~= b.last_gesture or #b.gestures == 1 then from[#from + 1] = g end end
    if not start_gesture(b, from[math.random(#from)], now) then b.next_gesture = now + 1.0 end
end

-- Where they stand ---------------------------------------------------------------------------------------------
local function cam_home()
    local folder = menu_folder
    local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    local pl = sc and safe(sc.call, sc, "findGameObject(System.String)", "pl9000")
    local p = pl and safe(function() return pl:call("get_Transform"):call("get_Position") end)
    return p or (S.cam and S.cam.pos) or Vector3f.new(55.66, -34.82, 112.96), folder
end
-- the place everything is measured from: the hall's, or the menu's own
local function base()
    local h = hall()
    if h then return Vector3f.new(h.x, h.y, h.z) end
    return nil
end
-- The ground's height under x, z, looked for from 1.2 m over y to 2.5 m under it: the scene's terrain (its pieces are
-- named like x51z53; the menu's field is a piece of the village's own map, bot B 2026-12-21) or the hall's floor (its
-- place's "ground": the room's name), found with the game's ray. nil when there is none there. Each place is asked once (again after 1 s while nothing was found). The query
-- and its result are made once and kept for good.
local GROUND = { cache = {} }
function coop8_stage_ground(x, z, y)
    local key = string.format("%.2f:%.2f", x, z)
    local pat = tune("ground") or "^x%d+z%d+$"
    local c = GROUND.cache[key]
    if c and (c.y or os.clock() - c.t < 1.0) then return c.y end
    c = { t = os.clock() }
    GROUND.cache[key] = c
    local R = S.ray
    if not R then
        local q, r = sdk.create_instance("via.physics.CastRayQuery"), sdk.create_instance("via.physics.CastRayResult")
        q, r = q and q:add_ref_permanent(), r and r:add_ref_permanent()
        if not (q and r) then return nil end
        R = { q = q, r = r }
        S.ray = R
    end
    local sys, st = sdk.get_native_singleton("via.physics.System"), sdk.find_type_definition("via.physics.System")
    local best = safe(function()
        R.q:call("setRay(via.vec3, via.vec3)", Vector3f.new(x, y + 1.2, z), Vector3f.new(x, y - 2.5, z))
        R.q:call("clearOptions")
        R.q:call("enableAllHits")
        R.r:call("clear")
        sdk.call_native_func(sys, st, "castRay(via.physics.CastRayQuery, via.physics.CastRayResult)", R.q, R.r)
        local top = nil
        for i = 0, math.min((R.r:call("get_NumContactPoints") or 0), 16) - 1 do
            local col = R.r:call("getContactCollidable(System.UInt32)", i)
            local go = col and col:call("get_GameObject")
            local name = go and go:call("get_Name")
            local cp = R.r:call("getContactPoint(System.UInt32)", i)
            local p = cp and cp:get_field("Position")
            if p and type(name) == "string" and name:match(pat) and (not top or p.y > top) then top = p.y end
        end
        return top
    end)
    c.y = best
    return best
end
function coop8_stage_slot_pos(i, n)
    local home = base() or cam_home()
    home = Vector3f.new(home.x + tune("ox"), home.y, home.z + tune("oz"))
    local yaw = math.rad(tune("cam_yaw"))
    local fx, fz = -math.sin(yaw), -math.cos(yaw)          -- the view's heading on the ground
    local rx, rz = math.cos(yaw), -math.sin(yaw)           -- its right
    local more = math.max(0, n - 2)
    local side = tune("lateral") + more * tune("lateral_more") + (i - (n + 1) / 2) * (tune("spacing") + (merc() and KIT_ROOM or 0))
    local line = tune("dist") + more * tune("dist_more")
    local d = line + (n > 1 and BACK[i] or 0)
    side = side * d / line
    local pos = Vector3f.new(home.x + fx * d + rx * side, home.y + tune("dy") + (d - 3.0) * tune("rise"), home.z + fz * d + rz * side)
    -- on the ground under them (the path slopes sideways as well; dy and rise are the height without it)
    local g = coop8_stage_ground(pos.x, pos.z, pos.y)
    if g then pos = Vector3f.new(pos.x, g + tune("sink"), pos.z) end
    local cx, cz = home.x - pos.x, home.z - pos.z            -- facing the camera (+z turned by yaw a: (sin a, cos a))
    return pos, math.atan(cx, cz)
end

-- The camera -------------------------------------------------------------------------------------------------------
local function camera_tr()
    local cam = sdk.get_primary_camera()
    local go = cam and safe(cam.call, cam, "get_GameObject")
    return cam, go and safe(go.call, go, "get_Transform")
end
local function hold_camera()
    local cam, tr = camera_tr()
    if not tr then return end
    if not S.cam then
        S.cam = { pos = tr:call("get_Position"), rot = tr:call("get_Rotation"), fov = safe(cam.call, cam, "get_FOV") }
    end
    local home = base() or S.cam.pos
    local y, p = math.rad(tune("look_yaw") or tune("cam_yaw")) / 2, math.rad(tune("look_pitch") or tune("cam_pitch")) / 2
    local qy = Quaternion.new(math.cos(y), 0.0, math.sin(y), 0.0)
    local qx = Quaternion.new(math.cos(p), math.sin(p), 0.0, 0.0)
    tr:call("set_Rotation", qy * qx)
    tr:call("set_Position", Vector3f.new(home.x + tune("ox"), home.y + tune("cam_up"), home.z + tune("oz")))
    safe(cam.call, cam, "set_FOV", tune("fov") + 0.0)
end
local function give_camera_back()
    if not S.cam then return end
    local cam, tr = camera_tr()
    if tr then
        safe(tr.call, tr, "set_Position", S.cam.pos)
        safe(tr.call, tr, "set_Rotation", S.cam.rot)
        if S.cam.fov then safe(cam.call, cam, "set_FOV", S.cam.fov + 0.0) end
    end
    S.cam = nil
end

-- The tags -----------------------------------------------------------------------------------------------------------
-- Over each body: the member's name, under it their view's icon and their status (Host / Ready / Not ready). They are
-- coop8_lobbyui.lua's (the game's own GUI text and pictures, in the main menu's GUI: 1920x1080, top-left origin, over
-- the 16:9 picture, bots 2026-12-21): this script says where, each frame. Where that screen can't be made, the name
-- and status are drawn here as coop8_marker.lua draws names (REFramework's font, a soft shadow; no icon).
local INK, DIM, GOLD, GREEN, SHADE = 0xFFDCE7EC, 0xFFA8A8A8, 0xFF7FC8E8, 0xFF96D696, 0xC0000000
local T = S.tags or {}
S.tags = T
T.drawn = T.drawn or {}

-- the first n characters of a UTF-8 text (never half of one)
local function chars(s, n)
    local ok, at = pcall(utf8.offset, s, n + 1)
    if ok and at then return s:sub(1, at - 1) end
    return s
end
function coop8_stage_tag_text(row)
    local name = tostring(row and row.name or "")
    name = name:gsub("[%c<>]", ""):gsub("^%s+", ""):gsub("%s+$", "")
    name = chars(name, 32)
    if name == "" or name == "-" then name = "Player" end
    local status = nil
    if row and row.host then status = "Host"
    elseif row and (row.look or row.view) then status = row.ready == true and "Ready" or "Not ready" end
    return name, status
end

local function fonts(H)
    if T.fonts ~= nil and T.fonts_h == H then return T.fonts end
    T.fonts, T.fonts_h = false, H
    if not (imgui and imgui.load_font and imgui.push_font) then return T.fonts end
    local k = math.max(0.75, math.min(2.2, H / 1080))
    local ok1, big = pcall(imgui.load_font, nil, math.max(12, math.floor(19 * k)))
    local ok2, small = pcall(imgui.load_font, nil, math.max(10, math.floor(14 * k)))
    if ok1 and ok2 and big and small then T.fonts = { big = big, small = small, t = os.clock() } end
    return T.fonts
end
local function font(size) return T.fonts and os.clock() - T.fonts.t > 1.0 and T.fonts[size] or nil end
local function text_mid(s, x, y, col, size)
    local f = font(size)
    if f then pcall(imgui.push_font, f) end
    local v = imgui.calc_text_size and safe(imgui.calc_text_size, s)
    local w = v and v.x or #s * (size == "small" and 7 or 9)
    pcall(draw.text, s, x - w / 2 + 1, y + 1, SHADE)
    pcall(draw.text, s, x - w / 2, y, col)
    if f then pcall(imgui.pop_font) end
end

-- The mouse on our own view's icon: a press changes our view (owner 2026-12-21). The press must begin on the icon; not
-- while a menu of REFramework or the mod's F9 page is over the game.
local ICON_REACH = 24                  -- the menu GUI's px around the icon's middle that count
local mouse_td = sdk.find_type_definition("via.hid.Mouse")
local function pointer(ox, oy, g)
    local f = coop8_stage_pointer_fake
    if type(f) == "table" then return f.x, f.y, f.down == true end
    if coop8_split_keys and not coop8_split_keys() then return nil end
    if reframework and reframework.is_drawing_ui and safe(reframework.is_drawing_ui, reframework) == true then return nil end
    if coop8_menu_state and coop8_menu_state.open then return nil end
    local p = safe(imgui.get_mouse)
    local ms = safe(sdk.get_native_singleton, "via.hid.Mouse")
    local dev = ms and mouse_td and safe(sdk.call_native_func, ms, mouse_td, "get_MergedDevice")
    if not (p and dev) then return nil end
    local b = math.floor(tonumber(safe(dev.call, dev, "get_Button")) or 0) | math.floor(tonumber(safe(dev.call, dev, "get_ButtonDown")) or 0)
    return (p.x - ox) * g, (p.y - oy) * g, (b & 1) == 1
end
local function view_icon(at, ox, oy, g)
    local x, y, down = pointer(ox, oy, g)
    local on = at ~= nil and x ~= nil and math.abs(x - at.x) <= ICON_REACH and math.abs(y - at.y) <= ICON_REACH
    local pressed = down == true and T.down ~= true
    T.down = x == nil or down == true          -- (unknown counts as held: no press on the way out of another menu)
    if on and pressed and coop8_lobby_set_view and coop8_lobby_view then
        coop8_lobby_set_view(coop8_lobby_view() ~= "tps")
    end
    return on
end
local function tags_frame(now)
    local drawn = {}
    T.drawn = drawn
    local ui = coop8_lobbyui_tags
    if not S.active then T.down, T.hot = true, false if ui then ui({}) end return end
    -- under another of the game's screens (Options, the difficulty choice, a question box: coop8_menu.lua), no tags
    local screen = coop8_menu_game_screen and coop8_menu_game_screen(now) or "main"
    if screen ~= "main" then T.down, T.hot = true, false if ui then ui({}) end return end
    local size = safe(imgui.get_display_size)
    local W, H = size and size.x or 1920, size and size.y or 1080
    -- the game's 16:9 picture in the window (letterboxed), for the menu GUI's coordinates
    local vw = math.min(W, H * 16 / 9)
    local vh, ox = vw * 9 / 16, (W - vw) / 2
    local oy = (H - vh) / 2
    local g = 1920 / vw
    local k = vh / 1080
    local list = members()
    local where, mine = {}, nil
    for slot = 1, MAX_BODIES do
        local b, m = S.bodies[slot], list[slot]
        local sp = b and b.shown and m and b.pos and draw.world_to_screen(Vector3f.new(b.pos.x, b.pos.y + (b.tall or TAG_UP), b.pos.z))
        if sp then
            local name, status = coop8_stage_tag_text(m)
            -- (ours straight from the game: the session's own data comes round twice a second)
            local mv = m.me and coop8_lobby_view and safe(coop8_lobby_view) or m.view
            local view = (mv == "fps" or mv == "tps") and mv or nil
            if m.me then mine = slot end
            where[slot] = { gx = (sp.x - ox) * g, gy = (sp.y - oy) * g, name = name, status = status, view = view }
            drawn[#drawn + 1] = { id = m.id, slot = slot, name = name, status = status, view = view, x = sp.x, y = sp.y - 30 * k, icon_shown = false }
        end
    end
    if mine and where[mine] then where[mine].hot = T.hot == true end
    local shown = ui and ui(where) or nil
    if shown then
        for _, d in ipairs(drawn) do
            local i = shown[d.slot]
            d.icon_shown = i ~= nil and i.icon == true
            d.icon_at = d.icon_shown and { x = i.x, y = i.y, size = i.size } or nil
        end
        local at = mine and shown[mine]
        T.hot = view_icon(at and at.icon and at or nil, ox, oy, g)
        return
    end
    fonts(H)
    for _, d in ipairs(drawn) do
        local w = where[d.slot]
        local sx, sy = ox + w.gx / g, oy + w.gy / g
        text_mid(d.name, sx, sy - 48 * k, INK, "big")
        if d.status then text_mid(d.status, sx, sy - 22 * k, d.status == "Host" and GOLD or d.status == "Ready" and GREEN or DIM, "small") end
    end
end
function coop8_stage_tags() return T.drawn or {} end

-- Clear --------------------------------------------------------------------------------------------------------------
function coop8_stage_clear()
    for _, b in pairs(S.bodies) do destroy_body(b) end
    S.bodies = {}
    if coop8_lobbyui_tags then pcall(coop8_lobbyui_tags, {}) end
    T.drawn = {}
    release_files()
    give_camera_back()
    S.active = false
    if coop8_lobbyscene_use then pcall(coop8_lobbyscene_use, false) end
end
-- a reload: the last copy's bodies go (its callbacks stop with its GEN); REFramework's "Reset scripts" the same, before
coop8_stage_clear()
pcall(re.on_script_reset, function() if coop8_stage_gen == GEN then pcall(coop8_stage_clear) end end)

function coop8_stage_gesture(slot, clip)
    local b = S.bodies[slot]
    return b ~= nil and start_gesture(b, clip, os.clock()) == true
end
function coop8_stage_bodies()
    local out = {}
    for slot = 1, MAX_BODIES do
        local b = S.bodies[slot]
        if b then
            local endf = b.layer and tonumber(safe(b.layer.call, b.layer, "get_EndFrame") or 0) or 0
            out[#out + 1] = { id = b.id, look = b.key, built = b.root ~= nil, root = b.root, endf = endf, pos = b.pos,
                frame = b.layer and tonumber(safe(b.layer.call, b.layer, "get_Frame") or 0) or 0, shown = b.shown == true,
                state = b.state, clip = b.layer and safe(b.layer.call, b.layer, "get_MotionID") or nil, gestures = b.gestures,
                gesture_t = b.gesture_t,
                -- (bot tests) the weapon: its object, whether its hold and its own clip play
                weapon = b.kit and b.kit.go or nil, held = b.kit ~= nil and b.kit.done == true and not b.kit.failed
                    and safe(b.kit.layer.call, b.kit.layer, "get_MotionID") == b.kit.clip,
                weapon_ok = b.kit ~= nil and b.kit.own == nil }
        end
    end
    return out
end

-- the hold's clip is found under the weapon's type only, the stand's under none: once bound, each stays
local function kit_step(b, slot, now)
    local k = b.kit
    if k and k.own and now >= (k.own_t or 0) then
        k.own_t, k.own_tries = now + 0.2, k.own_tries + 1
        if bind_clip(k.own, 0, k.own_clip) > 0 or k.own_tries > 25 then k.own = nil end
    end
    if not k or k.done or b.state == "clip" or now < (k.next_t or 0) then return end
    if safe(k.layer.call, k.layer, "get_MotionID") == k.clip then
        k.done = true
        safe(k.layer.call, k.layer, "set_BlendRate", 1.0)
        safe(b.mo.call, b.mo, "set_TargetBankType", 0)
        return
    end
    k.next_t, k.tries = now + 0.2, k.tries + 1
    if k.tries > 25 then
        k.done, k.failed = true, true
        safe(b.mo.call, b.mo, "set_TargetBankType", 0)
        log("body " .. slot .. ": its weapon's hold never bound")
        return
    end
    safe(b.mo.call, b.mo, "set_TargetBankType", k.type)
    if change6() then pcall(CHANGE6.call, CHANGE6, k.layer, 0, k.clip, 0.0, 0.0, 2, 0) end
    safe(k.layer.call, k.layer, "set_Speed", 1.0)
end
-- Each frame ---------------------------------------------------------------------------------------------------------
-- a body that went with its folder (a load starting under the lobby) is forgotten, not called on: built again if the
-- scene still shows (review 2026-12-21)
local function drop_gone()
    for _, b in pairs(S.bodies) do if b.root and not coop8_alive(b.root) then destroy_body(b) b.key = nil end end
end
local function step(now)
    local folder = menu_scene_folder(now)
    local list = folder and members() or {}
    if #list == 0 then
        if S.active then log("the lobby's scene cleared") coop8_stage_clear() end
        return
    end
    S.active = true
    if coop8_lobbyscene_use then pcall(coop8_lobbyscene_use, true) end       -- (each frame: the hall goes when this stops)
    local n = math.min(#list, MAX_BODIES)
    for slot = n + 1, MAX_BODIES do
        if S.bodies[slot] then destroy_body(S.bodies[slot]) S.bodies[slot] = nil end
    end
    for slot = 1, n do
        local m = list[slot]
        local c = look_of(m.look)
        local b = S.bodies[slot]
        if not b then b = { objs = {} } S.bodies[slot] = b end
        b.id = m.id
        b.pos, b.yaw = coop8_stage_slot_pos(slot, n)
        -- the look this slot wants: its character once its files have loaded (Ethan if they never do)
        local want = c
        -- (its size and weapon too: the host changed what the session plays)
        if b.root and b.key == c.key and (b.scale ~= stand_of(c).scale or b.kit_def ~= kit_of(c)) then destroy_body(b) end
        if c.key ~= b.key or not b.root then
            local st = files_state(c, folder, now)
            if st == "failed" then want = ETHAN st = files_state(ETHAN, folder, now) end
            if st == "ok" and (want.key ~= b.key or not b.root) then build_body(b, want, slot, folder) end
        end
        if b.layer and b.state == "clip" then
            if now >= (b.next_t or 0) then
                b.next_t, b.tries = now + 0.5, b.tries + 1
                if bind_clip(b.layer, b.stand_id, b.stand_clip, b.stand_id == 0 and stand_start(b) or 0) > 0 then
                    b.state = "stand"
                    b.gesture, b.next_gesture, b.last_gesture = nil, nil, nil
                    b.gestures = b.mo and b.stand_id == 0 and gestures_of(b.mo, b.key, b.kit ~= nil) or {}
                    for _, go in ipairs(b.objs) do safe(go.call, go, "set_DrawSelf", true) end
                    b.shown = true
                elseif b.tries > 20 then
                    b.state = "stuck"
                    for _, go in ipairs(b.objs) do safe(go.call, go, "set_DrawSelf", true) end
                    b.shown = true
                    log("body " .. slot .. ": its stand clip never bound")
                end
            end
        end
        if b.layer then kit_step(b, slot, now) end
        if b.layer then gestures_step(b, slot, now) end
        if b.face and not b.face.done and now >= (b.face.next_t or 0) then
            b.face.next_t, b.face.tries = now + 0.5, (b.face.tries or 0) + 1
            if bind_clip(b.face.layer, 0, 0) > 0 or b.face.tries > 20 then b.face.done = true end
        end
        tint_hair(b.hair, now)
    end
    gesture_turn(now)
end
-- placed (and the camera held) before the game's late update, each frame the scene shows
local function place()
    if not S.active then return end
    drop_gone()
    for _, b in pairs(S.bodies) do
        if b.rtr and b.pos then
            local h = (b.yaw or 0) / 2
            safe(b.rtr.call, b.rtr, "set_Position", Vector3f.new(b.pos.x, b.pos.y + (b.lift or 0), b.pos.z))
            safe(b.rtr.call, b.rtr, "set_Rotation", Quaternion.new(math.cos(h), 0.0, math.sin(h), 0.0))
        end
    end
end
re.on_pre_application_entry("LateUpdateBehavior", function()
    if coop8_stage_gen ~= GEN then return end
    local ok, err = pcall(place)
    if not ok then log("place error: " .. tostring(err)) end
end)
-- the camera after the game's late update (the menu turns its own back there: set before it, only the FOV held, bot B
-- 2026-12-21) and again before rendering
re.on_application_entry("LateUpdateBehavior", function()
    if coop8_stage_gen ~= GEN or not S.active then return end
    local ok, err = pcall(hold_camera)
    if not ok then log("camera error: " .. tostring(err)) end
end)
re.on_pre_application_entry("BeginRendering", function()
    if coop8_stage_gen ~= GEN or not S.active then return end
    local ok, err = pcall(hold_camera)
    if not ok then log("camera error: " .. tostring(err)) end
end)
re.on_frame(function()
    if coop8_stage_gen ~= GEN then return end
    local ok, err = pcall(step, os.clock())
    if not ok then log("frame error: " .. tostring(err)) end
    ok, err = pcall(tags_frame, os.clock())
    if not ok and os.clock() - (T.err_t or -100) > 10 then T.err_t = os.clock() log("tags error: " .. tostring(err)) end
end)
log("loaded (generation " .. GEN .. ")")
