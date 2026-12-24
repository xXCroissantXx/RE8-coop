-- coop8_weapons.lua: village-coop, the friend's weapon: the gun in their hand and its sounds where they are.
-- Design after Molded Together's coop_gunsound.lua (RE7); RE8 facts (NOTES.md, 2026-11-27):
--   * the gun in hand: PlayerUpdater.get_playerGun():get_equipWeaponObject() -> app.WeaponGunCore, whose
--     <owner> GameObject ("ri3046_Inventory" for the handgun) holds via.render.Mesh
--     (Character/It/it02/000/it02_000_Handgun_01.mesh + .mdf2) and app.WwiseContainerApp; it hangs off the player's
--     joint "R_Wep" (Transform.get_ParentJoint) at a small local offset.
--   * every sound the gun makes goes through app.WwiseContainerApp.triggered(GameObject, via.wwise.RequestInfo, ...)
--     on that container; RequestInfo.get_TriggerId() is the sound (handgun shot = 3945663127: 4 shots, 4 triggers).
--   * a game that owns the same gun has the same container loaded (ri3046_Inventory in the owner's game while they
--     held another gun), and app.WwiseContainerApp.trigger(UInt32, via.vec3, Action) plays a sound at a position.
-- Events (coop8_ghost.lua's reliable channel):
--   wequip <object> <mesh path> <joint> <lx> <ly> <lz> <qx> <qy> <qz> <qw>     the gun now in hand ("wequip -": none)
--   wsnd <object> <trigger id>                                                  a sound the gun just made
-- SAFETY RULE: objects are looked up again by address; nothing cached is called once it may be gone.
-- Never SKIPs a hooked method.

local GEN = (coop8_weapons_gen or 0) + 1
coop8_weapons_gen = GEN
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local ref_log = log
local function log(msg) if ref_log then pcall(ref_log.info, "[coop8_weapons] " .. tostring(msg)) end end

coop8_weapons = coop8_weapons or {}
local W = coop8_weapons
W.sent, W.played, W.missing = W.sent or 0, W.played or 0, W.missing or {}
W.jack_banks = nil          -- (kept by copies before v0.5.6: other games' jack banks, no longer used)

local function player()
    local pm = sdk.get_managed_singleton("app.PropsManager")
    return pm and safe(pm.get_field, pm, "<Player>k__BackingField")
end
local function updater(go)
    local comps = go and safe(go.call, go, "get_Components")
    for _, c in ipairs(comps and safe(coop8_elements, comps) or {}) do
        local tn = safe(function() return c:get_type_definition():get_full_name() end) or ""
        if tn:find("^app.PlayerUpdater") then return c end
    end
end
local function find_all(tn)
    local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    local arr = safe(function() return scene:call("findComponents(System.Type)", sdk.typeof(tn)) end)
    return arr and safe(coop8_elements, arr) or {}
end

-- Our gun ---------------------------------------------------------------------------------------------------------
-- A gun's mesh has its upgrades and variants as parts, and the game switches on only those the gun has: a model made
-- from the file shows them all (owner 2026-11-30: the stowed M1897 showed with a bayonet). So the parts the game has
-- off go over with the gun ("wparts <object> <off parts>" with wequip; on "wback" after the mesh) and are put on the
-- friend's model of the same gun.
local function off_parts(go)
    local m = go and safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.render.Mesh"))
    if not m then return "-" end
    local off = {}
    for i = 0, 63 do if safe(m.call, m, "getPartsEnable", i) == false then off[#off + 1] = tostring(i) end end
    return #off > 0 and table.concat(off, ",") or "-"
end
local function set_parts(go, csv)
    local m = go and csv and safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.render.Mesh"))
    if not m then return end
    local off = {}
    for i in csv:gmatch("%d+") do off[tonumber(i)] = true end
    for i = 0, 63 do
        local want = not off[i]
        local now = safe(m.call, m, "getPartsEnable", i)
        if now ~= nil and now ~= want then safe(m.call, m, "setPartsEnable", i, want) end
    end
end
-- the joint our gun hangs from, by name (Transform.get_ParentJoint gives a string: bots 2026-11-30; read as an object
-- it was always "R_Wep", audit 2026-12-18); "R_Wep" when unreadable or not one word (the wequip line's)
function coop8_weapons_joint_name(j)
    if type(j) == "userdata" then j = safe(j.call, j, "get_Name") end
    if type(j) == "string" and j:match("^%S+$") then return j end
    return "R_Wep"
end
-- one word of a line we send: "-" for nothing, an empty string or one with spaces (an empty DataContainerPath made
-- "a  b" and the friend's game dropped the whole wres line; audit 2026-12-18)
function coop8_weapons_word(x)
    if type(x) == "string" and x:match("^%S+$") then return x end
    return "-"
end
-- a blend's frames as "wlegs" sends them: digits and a point only (%g printed 1e-05, which the friend's game didn't read)
function coop8_weapons_frames(f)
    local t = string.format("%.2f", f):gsub("0+$", ""):gsub("%.$", "")
    return t
end
local my = { addr = nil, name = nil, sig = nil }
local function read_my_gun()
    local go = player()
    local u = updater(go)
    local g = u and safe(u.call, u, "get_playerGun")
    local w = g and safe(g.call, g, "get_equipWeaponObject")
    local wgo = w and safe(w.get_field, w, "<owner>k__BackingField")
    if not wgo then return nil end
    local tr = safe(wgo.call, wgo, "get_Transform")
    local mesh = safe(wgo.call, wgo, "getComponent(System.Type)", sdk.typeof("via.render.Mesh"))
    local mr = mesh and safe(mesh.call, mesh, "getMesh")
    local path = mr and safe(mr.call, mr, "get_ResourcePath")
    local joint = tr and safe(tr.call, tr, "get_ParentJoint")
    local lp = tr and safe(tr.call, tr, "get_LocalPosition")
    local lr = tr and safe(tr.call, tr, "get_LocalRotation")
    -- resource paths, so a friend who doesn't own this gun can build it (wres)
    local mo = safe(wgo.call, wgo, "getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
    local bank = mo and safe(mo.call, mo, "get_MotionBankAsset")
    local jm = mo and safe(mo.call, mo, "get_JointMap")
    local fxm = safe(wgo.call, wgo, "getComponent(System.Type)", sdk.typeof("via.effect.script.ObjectEffectManager"))
    local wc = safe(wgo.call, wgo, "getComponent(System.Type)", sdk.typeof("app.WwiseContainerApp"))
    local snd = {}
    for i = 0, (wc and safe(wc.call, wc, "getContainableAssetCount") or 0) - 1 do
        local h = safe(wc.call, wc, "getContainableAsset", i)
        local p2 = h and safe(h.call, h, "get_ResourcePath")
        if p2 then snd[#snd + 1] = p2 end
    end
    local res = string.format("%s %s %s %s", coop8_weapons_word(bank and safe(bank.call, bank, "get_ResourcePath")),
        coop8_weapons_word(jm and safe(jm.call, jm, "get_ResourcePath")),
        coop8_weapons_word(fxm and safe(fxm.get_field, fxm, "DataContainerPath")), coop8_weapons_word(#snd > 0 and table.concat(snd, ";") or nil))
    return { go = wgo, addr = safe(wgo.get_address, wgo), name = safe(wgo.call, wgo, "get_Name"), path = path, res = res,
        joint = coop8_weapons_joint_name(joint), lp = lp, lr = lr }
end
-- A story prop in our hand (it06: the handcuffs of Chapter 2_1's chase, playtest 2026-12-19): the game is running its
-- own sequence, which the story and the inventory hold are left to (coop8_story_push_ok, coop8_items_hold_letgo_ok)
function coop8_weapons_held_prop(path) return type(path) == "string" and path:find("/it06/") ~= nil end
function coop8_weapons_holding_prop() return coop8_weapons_gen == GEN and coop8_weapons_held_prop(my.path) end
-- (the friend's: what their hands hold in our game)
function coop8_weapons_friend_prop() local f = coop8_weapons_gen == GEN and W and W.F return f and f.info ~= nil and coop8_weapons_held_prop(f.info.path) or false end
local equip_t = 0
local function poll_equip(now)
    if now - equip_t < 0.3 then return end
    equip_t = now
    local g = read_my_gun()
    if g and not g.name then g = nil end               -- (just gone, in a load: The Mercenaries, 2026-12-22)
    my.addr, my.name, my.go, my.path = g and g.addr or nil, g and g.name or nil, g and g.go or nil, g and g.path and g.path:gsub("%.mesh$", "") or nil
    local sig = "-"
    if g and g.path and g.lp and g.lr then
        sig = string.format("%s %s %s %.4f %.4f %.4f %.5f %.5f %.5f %.5f", g.name, (g.path:gsub("%.mesh$", "")), g.joint,
            g.lp.x, g.lp.y, g.lp.z, g.lr.x, g.lr.y, g.lr.z, g.lr.w)
    end
    -- sent when it changes, and again every 10 s (a friend whose script reloaded, or who missed it, catches up)
    if sig ~= my.sig or now - (my.sent_t or 0) > 10 then
        my.sent_t = now
        -- resource paths first, so they are there when the model is built
        if g and g.res and coop8_send_event then coop8_send_event("wres " .. g.name .. " " .. g.res) end
        my.parts_msg = g and g.name and ("wparts " .. g.name .. " " .. off_parts(g.go)) or nil
        if sig == my.sig then
            if coop8_send_event then coop8_send_event("wequip " .. sig) if my.parts_msg then coop8_send_event(my.parts_msg) end end
            return
        end
        my.sig = sig
        if coop8_send_event then coop8_send_event("wequip " .. sig) if my.parts_msg then coop8_send_event(my.parts_msg) end end
        log("our weapon: " .. sig)
    end
end

-- Upper body: our player's layer-1 clip (third-person Ethan: 2153 gun held, 2101 aiming, 2130 aiming on the move;
-- from the owner's recorded play, 2026-11-27), sent when it changes; "wpose -" when the layer is off or no gun is held.
--   wpose <clip> <bank type>   (Motion.TargetBankType: which weapon's clips)
-- Whole-body actions on our layer 0 (attacks, stabs, guard; ids from the animation catalogue, NOTES.md
-- 2026-11-27): sent as "wlegs <clip> <bank type> <blend frames> <curve> <mode>" while they play, "wlegs -" when walking
-- takes over again. The blend is the one our game put the clip on with (the layer's InterpolationFrame /
-- InterpolationCurve / InterpolationMode): the friend's body comes into the action the same way (2026-12-01: it took 4
-- frames, linear, crossfading, for every action, and the legs flicked into a drop the game eases into over 20 frames -
-- R_Shin 13 degrees a frame against our own 4; with the game's length but crossfading, the drop - a 40-frame loop - went
-- on under the landing and wrapped to its first pose: 12 degrees in a frame. The game holds the old pose: FrontFade).
-- 2026-11-27 (interactions): not only attacks - every layer-0 clip that isn't walking / standing / turning is shared:
-- climbing on (400) / over (490), dropping down (404-407), landing (408, 414), the barn shelf push (5600/5601),
-- hit reactions (611-614), recovery (2790)... (owner's recorded play + animation catalogue). Walking is left to the
-- friend's body, which picks its own walking clips from the movement.
local function is_walking(id)
    return id <= 10 or (id >= 20 and id <= 48) or id == 92 or id == 93
        or (id >= 2000 and id <= 2036) or (id >= 2100 and id <= 2130) or (id >= 3000 and id <= 3058)
        or (id >= 9000 and id <= 9030) or id >= 4294967295
end
local function is_leg_action(id) return id ~= nil and not is_walking(id) end
local legs_sent, ext_sent, jack_sent = nil, nil, nil
-- which MotionJackFsm2 drives our player (looked for only while we are jacked; remembered by address)
local jack_cache = { addr = nil, key = nil, t = -100 }
coop8_weapons_jack_cache = jack_cache      -- (for the tests)
local function jack_id(jgo)
    local p = jgo:call("get_Transform"):call("get_Position")
    return string.format("%s@%.1f,%.1f,%.1f", jgo:call("get_Name"):gsub("%s", "_"), p.x, p.y, p.z)
end
function jack_key_for(player_go)
    local now = os.clock()
    -- (a miss is kept 0.25 s too: jacked by a cutscene actor's jack, the search ran every frame; audit 2026-12-18)
    if now - jack_cache.t < (jack_cache.key and 1.0 or 0.25) then return jack_cache.key end
    jack_cache.t = now
    local me = player_go:get_address()
    for _, j in ipairs(find_all("via.motion.MotionJackFsm2")) do
        local ok, key = pcall(function()
            local t = j:call("get_TargetGameObject")
            -- cutscene actors' jacks (ch01_0000_c21e000_00_A...) belong to the scene, which is shared on its own
            if t and t:get_address() == me and not j:call("get_GameObject"):call("get_Name"):match("c%d+e%d+") then
                return jack_id(j:call("get_GameObject"))
            end
        end)
        if ok and key then jack_cache.key, jack_cache.j = key, j return key end
    end
    jack_cache.key, jack_cache.j = nil, nil
    return nil
end
-- The game object of the controller that has our player (jack_key_for's), for coop8_gimmicks: the prop it is under.
function jack_go_for(player_go)
    if not jack_key_for(player_go) then return nil end
    local j = jack_cache.j
    return coop8_alive(j) and j:call("get_GameObject") or nil
end
-- The path of the list our jack (jack_key_for's) plays bank `bank` from (remembered per jack and bank).
local function jack_list_path(bank)
    local j = jack_cache.j
    if not coop8_alive(j) then return nil end
    local pc = jack_cache.path
    if pc and pc.j == j and pc.bank == bank then return pc.path end
    local path = nil
    pcall(function()
        for i = 0, (j:call("getActiveMotionBankCount") or 0) - 1 do
            local b = j:call("getActiveMotionBank", i)
            if b and b:call("get_BankID") == bank then
                local ml = b:call("get_MotionList")
                path = ml and ml:call("get_ResourcePath")
                break
            end
        end
    end)
    jack_cache.path = { j = j, bank = bank, path = path }
    return path
end
coop8_weapons_jack_id = jack_id
-- The friend's jack here: the exact "name@x,y,z" key (ladders and other fixed controllers), else the controller of
-- the same name nearest to the friend's body, within 5 m. A grab's controller belongs to the enemy and moves with it
-- (playtest 2026-11-29: ch01_0000_ch1301g46_00_A@-13.0 / -13.1 / -13.2 / -12.9 in one grab), so the key differs a
-- little between the games and the grab was never found. cands: { key, name, x, y, z }. Pure.
local JACK_NEAR = 5.0
local function match_jack(key, cands, fx, fy, fz)
    for _, c in ipairs(cands) do if c.key == key then return c end end
    local name = tostring(key):match("^(.-)@") or key
    if not fx then return nil end
    local best, bd = nil, JACK_NEAR * JACK_NEAR
    for _, c in ipairs(cands) do
        if c.name == name then
            local d = (c.x - fx) ^ 2 + (c.y - fy) ^ 2 + (c.z - fz) ^ 2
            if d <= bd then best, bd = c, d end
        end
    end
    return best
end
W.match_jack = match_jack

-- First person (2026-11-29) ------------------------------------------------------------------------------------
-- The first-person Ethan (bank Character/Ch/Animation/ch01_0000/motbank/ch01_0000Bank.motbank) has no upper-body
-- layer: with a weapon (TargetBankType not 0) everything plays on layer 0 from that weapon's list (ids 2xxx where
-- third person has 3xxx...). The friend's body is the third-person Ethan, whose weapon lists have the same named
-- slots for every weapon (2001 ReadyIdle, 2101 AimIdle, 2130 AimMove, 2153 AimAttack, 2170 Reload...: frames -1,
-- picked by the bank type), so our clip's NAME is turned into that slot and sent as "wpose".
-- Without a weapon, layer 0 clips are the same ids in both modes except these (catalogues of both banks, matched by
-- clip name, dev/bottest/snip/anim_catalog.lua); a few have no third-person clip at all (nil).
local FP_LEGS = { [490] = 492, [495] = 492, [606] = 605, [608] = 607, [611] = 610, [613] = 612, [623] = 622, [757] = 1757,
    [780] = 781, [2301] = 2303, [2790] = 2791, [9030] = false }
-- (playtest 2026-12-19) Sprint is 2035 ReadySprintStart, which a third-person game holds for the whole sprint; sent as
-- 2030 (the walking upper body) the friend's arms and chest swung at walking pace over sprinting legs.
-- (owner 2026-12-21: "make sure third person animations are always played on the friends body even if they are playing
-- in first person": every weapon clip of first person's lists put through this table against third person's lists,
-- bank 0, both catalogues. Three kinds had no third-person clip to show: a shell-by-shell reload - revolvers and pump
-- shotguns, Reload_Start / _Loop / _End or ReloadStart..., sent as the magazine reload 2170, which lists 104 and 160
-- don't have: third person's are 2171 / 2172 / 2173 in all five lists; a thrown explosive - no slot, or 2153, which
-- list 200 doesn't have: 2190 ThrowBomb; the knife's grip change and the launcher's ammunition change: 2115 ChangeMode.
-- A mine being set has no third-person clip: nothing sent. dev/bottest/snip/t_fp_slots.lua)
local FP_SLOTS = {   -- first match on the clip name wins (knife: Pose_* is its aim, PoseWalk aiming on the move)
    { "Grapple", nil }, { "Throwbomb_100_Throw", 2190 }, { "Throwbomb_111_Attack", 2190 },
    { "AimShoot", 2153 }, { "GuardShoot", 2250 }, { "Shoot", 2153 }, { "Attack", 2153 }, { "1shot", 2153 },
    { "Reload_Start", 2171 }, { "ReloadStart", 2171 }, { "Reload_Loop", 2172 }, { "ReloadLoop", 2172 },
    { "Reload_End", 2173 }, { "ReloadEnd", 2173 }, { "ChangeMode", 2115 }, { "Change_Bullet", 2115 },
    { "Aim_Start", 2100 }, { "Aim_In", 2100 }, { "Aim_End", 2102 }, { "Aim_Out", 2102 }, { "Aim", 2101 },
    { "Pose_Start", 2100 }, { "Pose_End", 2102 }, { "PoseWalk", 2130 }, { "Pose", 2101 },
    { "Guard_Walk", 2230 }, { "Guard_Damage", 757 }, { "Guard", 2200 }, { "Reload", 2170 }, { "GetWep", 2006 },
    { "Idle_Start", 2000 }, { "Idle_End", 2002 }, { "Walk", 2030 }, { "Jog", 2030 }, { "Sprint", 2035 },
    { "ReadyMove", 2030 }, { "Landing", 2330 }, { "Punch", 2350 }, { "Idle", 2001 },
}
local AIM_MOVE_ABOVE = 0.5   -- m/s: aiming while moving is AimMove
local fp = { t = -1, on = false, names = {}, speed = 0, prev = nil }
local function first_person(now)
    if now - fp.t >= 1.0 then
        fp.t = now
        local m = sdk.find_type_definition("app.UtilApp"):get_method("isTPSGameMode")
        local ok, v = pcall(m.call, m, nil)
        fp.on = ok and v == false
    end
    return fp.on
end
local info_by_idx = nil
for _, mt in ipairs(sdk.find_type_definition("via.motion.Motion"):get_methods()) do
    if mt:get_name() == "getMotionInfoByIndex" and #(mt:get_param_types() or {}) == 3 then info_by_idx = mt end
end
-- clip id -> name for the weapon list our body uses now (read once per bank type, ~55 clips)
local function clip_name(mo, bt, id)
    local t = fp.names[bt]
    if not t and info_by_idx then
        t = {}
        local n = safe(mo.call, mo, "getMotionCount", 0) or 0
        for i = 0, n - 1 do
            local info = sdk.create_instance("via.motion.MotionInfo")
            if info then
                info = info:add_ref(); safe(info.call, info, ".ctor")
                if pcall(info_by_idx.call, info_by_idx, mo, 0, i, info) then
                    local mid, nm = safe(info.call, info, "get_MotionID"), safe(info.call, info, "get_MotionName")
                    if mid and nm and t[mid] == nil then t[mid] = nm end
                end
            end
        end
        if n > 0 then fp.names[bt] = t end      -- not cached while the list isn't set up yet
    end
    return t and t[id]
end
local function fp_slot(name)
    for _, s in ipairs(FP_SLOTS) do
        if name:find(s[1], 1, true) then return s[2] end
    end
    return nil
end
W.fp_clip_name, W.fp_slot = clip_name, fp_slot      -- for checking in game
-- What a third-person player would send, from our first-person body: wpose ("<slot> <bank type>" or "-") and the
-- layer-0 clip for wlegs (nil: none).
-- Weaponless block (playtest 2026-11-29: the third-person player never saw the first-person friend block). First
-- person plays the guard on layer 0 (2300-2312, partly blend nodes the friend's body can't play there); a
-- third-person player's block goes out as an arm pose ("wpose 2311 0" guarding, "wpose 2301 0" guarding on the
-- move, seen in the owner's log), and the friend's body shows that. So a first-person block is sent the same way.
local KNIFE_TYPES = { [30] = true, [310] = true }   -- Knife, the second knife list (ch01_2000_Knife)
local FP_GUARD = { [2300] = 2311, [2302] = 2311, [2305] = 2311, [2306] = 2311, [2310] = 2311, [2311] = 2311, [2312] = 2311,
    [2301] = 2301 }
-- What a third-person player would send for our first-person clip: the wpose text ("<slot> <bank type>" or "-") and
-- the layer-0 clip for wlegs (nil: none). Pure (the name is only needed with a weapon).
local function fp_decide(bt, id, name, speed)
    if bt == 0 then
        if FP_GUARD[id] then return tostring(FP_GUARD[id]) .. " 0", nil end
        local leg = FP_LEGS[id]
        if leg == false then return "-", nil end
        return "-", leg or id
    end
    local slot = name and fp_slot(name)
    if not slot then return "-", nil end
    if slot == 2101 and speed > AIM_MOVE_ABOVE then slot = 2130 end
    -- Knife attacks go on the arms AND the legs (the whole body), as a third-person player sends them. Recorded in
    -- both modes (bots A / B, 2026-11-29): third person stabs (aim held, Attack) with AimAttackC 2152 and slashes
    -- with MeleeAttackL 2150 / MeleeAttackR 2151; first person plays Knife_150_PoseAttack 2407 for the stab and
    -- MeleeAttackL 2400 / R 2401 (or Knife_100_Attack_L / R) for slashes. Every knife attack used to go out as 2151:
    -- the friend's stab showed as a slash (owner, 2026-11-29), a left slash as a right one.
    if slot == 2153 and KNIFE_TYPES[bt] then
        local k = 2151
        if name:find("PoseAttack", 1, true) then k = 2152
        -- (a whole word: "Attack_L" alone would also take a name like "Attack_Low", review M13)
        elseif name:find("AttackL%f[%A]") or name:find("Attack_L%f[%A]") then k = 2150 end
        return tostring(k) .. " " .. tostring(bt), k, bt
    end
    return tostring(slot) .. " " .. tostring(bt), nil
end
W.fp_decide = fp_decide
local function layer_clip(mo, i)
    local L = safe(mo.call, mo, "getLayer", i)
    local id = L and safe(L.call, L, "get_MotionID")
    local br = L and safe(L.call, L, "get_BlendRate") or 0
    if id and id < 4294967295 and br > 0.1 then return id end
    return nil
end
-- The blend a layer's clip came in with, as "wlegs" sends it: "<frames> <curve> <mode>" (nil if unreadable). The game
-- keeps them on the layer until its next change (bot A: a drop 20 frames, a landing 10, both curve 1 Smooth, mode 1
-- FrontFade; back to standing 20, mode 2 CrossFade).
local function layer_blend(mo, i)
    local L = safe(mo.call, mo, "getLayer", i)
    local f = L and safe(L.call, L, "get_InterpolationFrame")
    local c = L and tonumber(safe(L.call, L, "get_InterpolationCurve"))
    local m = L and tonumber(safe(L.call, L, "get_InterpolationMode"))
    if type(f) ~= "number" or f < 0 or f > 120 then return nil end
    return string.format("%s %d %d", coop8_weapons_frames(f), (c and c >= 0 and c <= 3) and c or 0, (m and m >= 0 and m <= 7) and m or 2)
end
W.layer_blend = layer_blend
local function fp_pose(go, mo, now)
    local p = safe(function() return go:call("get_Transform"):call("get_Position") end)
    if p then
        if fp.prev and now > fp.prev.t then
            local v = math.sqrt((p.x - fp.prev.x) ^ 2 + (p.z - fp.prev.z) ^ 2) / (now - fp.prev.t)
            fp.speed = fp.speed * 0.5 + v * 0.5
        end
        fp.prev = { x = p.x, z = p.z, t = now }
    end
    -- Where first person plays what (bot B with the handgun, 2026-11-29): the weapon clips on layers 1 AND 2 (the
    -- same clip on both: handgun idle 2420, aim end 2106), the body on layer 0 (idle 0, turning 4 / 5). Reading
    -- layer 0 alone found no weapon pose at all (playtest: the first-person friend sent 0 "wpose" in 2 h).
    local bt = safe(mo.call, mo, "get_TargetBankType") or 0
    local arms, arms_i = layer_clip(mo, 1), 1
    if not arms then arms, arms_i = layer_clip(mo, 2), 2 end
    local body = layer_clip(mo, 0)
    local pose, legs, lbt, lblend = "-", nil, nil, nil
    if arms then
        if bt ~= 0 then
            pose, legs, lbt = fp_decide(bt, arms, clip_name(mo, bt, arms), fp.speed)
            if legs then lblend = layer_blend(mo, arms_i) end        -- (a knife attack: the arms' layer's)
        elseif FP_GUARD[arms] then pose = fp_decide(0, arms, nil, fp.speed) end
    end
    if body then
        local bpose, blegs = fp_decide(0, body, nil, fp.speed)      -- body clips come from the weaponless lists
        if pose == "-" then pose = bpose end
        if not legs then legs, lbt, lblend = blegs, 0, blegs and layer_blend(mo, 0) end
    end
    return pose, legs, lbt, lblend
end
W.fp_live = fp_pose          -- for checking in game

local pose_sent, pose_t = nil, 0
local function poll_pose(now)
    if now - pose_t < 0.1 then return end
    pose_t = now
    local want = "-"
    local go = player()
    local fp_legs, fp_legs_bt, fp_legs_blend = nil, nil, nil
    if go and first_person(now) then
        local mo = safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
        if mo then want, fp_legs, fp_legs_bt, fp_legs_blend = fp_pose(go, mo, now) end
        -- Carrying the baby (coop8_carry.lua) in first person: the arm pose a third-person player sends for it, the
        -- baby held in both arms (owner 2026-11-30: "my friend who is playing in first person was holding the baby in
        -- one hand"; first person's own clips aren't the third-person body's). Third person sends 9001
        -- (Baby_001_Idle_Loop) and 9003 (Baby_020_Walk_Loop) with bank type 0 (the owner's log).
        if coop8_carry_mine and coop8_carry_mine() then want = fp.speed > AIM_MOVE_ABOVE and "9003 0" or "9001 0" end
    elseif go then          -- with or without a weapon (getting hit, recovering... play on layer 1 too)
        local mo = safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
        local L = mo and safe(mo.call, mo, "getLayer", 1)
        local id = L and safe(L.call, L, "get_MotionID")
        local br = L and safe(L.call, L, "get_BlendRate") or 0
        local bt = mo and safe(mo.call, mo, "get_TargetBankType") or 0
        if id and id < 4294967295 and br > 0.1 then want = tostring(id) .. " " .. tostring(bt) end
    end
    if want ~= pose_sent then
        pose_sent = want
        if coop8_send_event then coop8_send_event("wpose " .. want) end
    end
    local legs = "-"
    local ext = "-"
    if go then
        local mo = safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
        local L0 = mo and safe(mo.call, mo, "getLayer", 0)
        local id0 = L0 and safe(L0.call, L0, "get_MotionID")
        -- Clips from outside Ethan's own lists (ladder climbs and object-driven actions are expected to come from the
        -- object's event lists: the player's banks have no ladder-climb clip, 2026-11-27): a layer-0 clip whose bank
        -- id isn't one of ours-by-default (0 lists, 1 CamShake, 100 Chain) is sent with its list's path.
        --   wext <motlist path> <bank id> <clip>      ("wext -" when it's over)
        local bk0 = L0 and safe(L0.call, L0, "get_MotionBankID")
        if bk0 and bk0 ~= 0 and bk0 ~= 1 and bk0 ~= 100 and id0 and id0 < 4294967295 then
            local path = nil
            for i = 0, (safe(mo.call, mo, "getActiveMotionBankCount") or 0) - 1 do
                local b = safe(mo.call, mo, "getActiveMotionBank", i)
                if b and safe(b.call, b, "get_BankID") == bk0 then
                    local ml = safe(b.call, b, "get_MotionList")
                    path = ml and safe(ml.call, ml, "get_ResourcePath")
                    if path then break end
                end
            end
            if path then ext = path .. " " .. tostring(bk0) .. " " .. tostring(id0) end
        end
        if fp.on then          -- first person: only weaponless clips, renumbered to third person's (fp_pose)
            if fp_legs and is_leg_action(fp_legs) then
                legs = tostring(fp_legs) .. " " .. tostring(fp_legs_bt or 0) .. (fp_legs_blend and " " .. fp_legs_blend or "")
            end
        elseif is_leg_action(id0) then
            local b = layer_blend(mo, 0)
            legs = tostring(id0) .. " " .. tostring(safe(mo.call, mo, "get_TargetBankType") or 0) .. (b and " " .. b or "")
        end
    end
    if legs ~= legs_sent then
        legs_sent = legs
        if coop8_send_event then coop8_send_event("wlegs " .. legs) end
    end
    -- Ladders and other event actions (2026-11-27): the ladder's PlayerLadder_Up / _Down object has a
    -- via.motion.MotionJackFsm2 (bank Character/Ch/Animation/ch01_0000/motbank/ch01_0000Ladder.motbank) that drives
    -- ("jacks") our layer 0: the bot on a ladder had layer 0 Jacked, playing clips 0, 2, 4, 3 of bank 0 of that
    -- jack. Sent: which jack (object name and position, the same in both games), the bank id and the clip.
    --   wjack <name@x,y,z> <bank id> <clip> [<clip list path>]   ("wjack -" when our body is ours again)
    local jack = "-"
    if go then
        local mo = safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
        local L0 = mo and safe(mo.call, mo, "getLayer", 0)
        if L0 and safe(L0.call, L0, "get_Jacked") == true then
            local key = jack_key_for(go)
            local id0, bk0 = safe(L0.call, L0, "get_MotionID"), safe(L0.call, L0, "get_MotionBankID")
            if key and id0 and id0 < 4294967295 then
                jack = key .. " " .. tostring(bk0 or 0) .. " " .. tostring(id0)
                -- + the clip list's path as loaded here (resolved: "_GE/Environment/..."), for the friend's game to load
                -- (2026-12-01: the scene's own spelling doesn't load in a game that hasn't used the event)
                local path = jack_list_path(bk0 or 0)
                if path and not path:find("%s") then jack = jack .. " " .. path end
            end
        end
    end
    if jack ~= jack_sent then
        jack_sent = jack
        if coop8_send_event then coop8_send_event("wjack " .. jack) end
    end
    if ext ~= ext_sent then
        ext_sent = ext
        if coop8_send_event then coop8_send_event("wext " .. ext) end
    end
end

-- Shots: muzzle flash and smoke. Our gun's effect ids (WeaponGunCore.NormalMuzzleEffID / NormalSmokeEffID,
-- via.effect.script.EffectID: handgun 0/0 and 1/0) go with each shot; the friend's game asks its own copy of that
-- gun's via.effect.script.ObjectEffectManager for them at the muzzle ("vfx_muzzle" joint) of the gun on our body:
-- ObjectEffectManager.requestEffect(EffectID, vec3, Quaternion, GameObject, String, WwiseTriggerInfo) works at any
-- position (bot test 2026-11-27).
--   wshot <object> <flash container> <flash element> <smoke container> <smoke element>
local shot_t = 0
local function eff_pair(w, f)
    local e = w and safe(w.get_field, w, f)
    return e and (tostring(safe(e.get_field, e, "ContainerID") or 0) .. " " .. tostring(safe(e.get_field, e, "ElementID") or 0)) or "0 0"
end
if not coop8_weapons_shot_hooked then
    coop8_weapons_shot_hooked = true
    local gt = sdk.find_type_definition("app.PlayerGunPl1001")
    local sm = gt and gt:get_method("shoot")
    if sm then sdk.hook(sm, function(args) local h = coop8_weapons_on_shoot if h then pcall(h, args) end end, function(r) return r end) end
end
coop8_weapons_on_shoot = function(args)
    if coop8_weapons_gen ~= GEN then return end
    -- (an attack of our player's: a lycan it hurts now turns on us - coop8_enemies' aggro)
    if coop8_enemies_our_attack then pcall(coop8_enemies_our_attack, os.clock()) end
    if not my.name then return end
    local now = os.clock()
    if now - shot_t < 0.08 then return end           -- one shot calls shoot() several times
    shot_t = now
    local g = sdk.to_managed_object(args[2])
    local w = g and g:call("get_equipWeaponObject")
    if coop8_send_event then coop8_send_event("wshot " .. my.name .. " " .. eff_pair(w, "NormalMuzzleEffID") .. " " .. eff_pair(w, "NormalSmokeEffID")) end
end

-- Sounds: our gun's, sent; the friend's, played ---------------------------------------------------------------------
local playing_until = 0        -- while we play the friend's sound, our own hook stays quiet
local last_sent = {}
if not coop8_weapons_hooked then
    coop8_weapons_hooked = true
    local td = sdk.find_type_definition("app.WwiseContainerApp")
    for _, m in ipairs(td:get_methods()) do
        if m:get_name() == "triggered" then
            sdk.hook(m, function(args)
                local h = coop8_weapons_on_triggered
                if h then pcall(h, args) end
            end, function(r) return r end)
        end
    end
    log("hooks on WwiseContainerApp.triggered")
end
coop8_weapons_on_triggered = function(args)
    if coop8_weapons_gen ~= GEN or not my.addr or os.clock() < playing_until then return end
    local c = sdk.to_managed_object(args[2])
    local go = c and c:call("get_GameObject")
    if not go or go:get_address() ~= my.addr then return end
    local ri = sdk.to_managed_object(args[4])
    local id = ri and ri:call("get_TriggerId")
    if not id or id == 0 then return end
    local now = os.clock()
    if last_sent[id] and now - last_sent[id] < 0.03 then return end
    last_sent[id] = now
    if coop8_send_event then coop8_send_event("wsnd " .. my.name .. " " .. tostring(id)) W.sent = W.sent + 1 end
end

-- a sound container by object name (the friend's gun's container in our game: ours of the same gun)
local cont_cache, cont_t = {}, -100
local function container(name)
    local now = os.clock()
    local c = cont_cache[name]
    if c and coop8_alive(c) then
        -- validate: still in the scene list? (refresh the list at most every 3 s)
        if now - cont_t < 3 then return c end
    end
    cont_t = now
    cont_cache = {}
    for _, k in ipairs(find_all("app.WwiseContainerApp")) do
        local go = safe(k.call, k, "get_GameObject")
        local n = go and safe(go.call, go, "get_Name")
        if n and (n:find("^ri") or n:find("^wp")) and not cont_cache[n] then cont_cache[n] = k end
    end
    return cont_cache[name]
end
local trigger_at = nil
for _, m in ipairs(sdk.find_type_definition("app.WwiseContainerApp"):get_methods()) do
    local ps = m:get_param_types()
    if m:get_name() == "trigger" and #ps == 3 and ps[1]:get_name() == "UInt32" and ps[2]:get_full_name() == "via.vec3" then trigger_at = m end
end

-- The friend's gun model on their body ------------------------------------------------------------------------------
if W.F and W.F.go then pcall(W.F.go.call, W.F.go, "destroy", W.F.go) end     -- the previous load's model
-- The friend's weapon models are kept (2026-11-29): each weapon's model is built once, then hidden and shown again
-- as the friend switches (F.cache, by weapon). Before, every switch destroyed the model (with its effect manager and
-- sound container) and built a new one; the friend's game crashed (c0000005, a worker thread in via.dti.finalize)
-- 14 ms after one of those rebuilds while the owner switched knife <-> handgun every few s. Models are only
-- destroyed when this script reloads; a load that took them away just empties the cache.
-- Whoever the friend's character is, it holds the friend's real gun and carries their real stowed long gun (owner
-- 2026-11-30: "he is using his weapon kits not the guns I actually have"; v0.4.5 to v0.5.1 drew the character's own
-- weapons of the same kind instead).
local LONG = { shotgun = true, machinegun = true, sniper = true, grenadelauncher = true, bow = true, long = true }
local function gun_kind(path)
    local p = path and path:lower() or ""
    if p:find("/it01/") then return p:find("bomb") and "bomb" or "knife" end
    if p:find("handgun") or p:find("gyrojet") then return "handgun" end
    if p:find("silverbullet") then return "magnum" end
    if p:find("shotgun") then return "shotgun" end
    if p:find("machinegun") then return "machinegun" end
    if p:find("sniperrifle") then return "sniper" end
    if p:find("grenadelauncher") then return "grenadelauncher" end
    if p:find("/it02/") then return p:find("bow") and "bow" or "long" end
    return nil
end
-- A model's file must be loaded before the model is made: a mesh set before its file has loaded never gets its
-- joints and never draws (bot B 2026-11-30, a stowed shotgun: joints nil). So a stowed gun's file is asked for first,
-- and its model made once the file has loaded (a throwaway object given the mesh has joints; looked at 4 times a
-- second).
W.files = W.files or {}
local function want_file(path)
    if W.files[path] then return end
    local r = safe(sdk.create_resource, "via.render.MeshResource", path .. ".mesh")
    local mr = safe(sdk.create_resource, "via.render.MeshMaterialResource", path .. ".mdf2")
    if r then pcall(r.add_ref, r) end
    if mr then pcall(mr.add_ref, mr) end
    W.files[path] = { r = r, mr = mr, ready = false, t = -100, looks = 0 }
end
function coop8_weapons_file_giveup(looks) return (looks or 0) >= 60 end
local function file_ready(path)
    want_file(path)
    local f = W.files[path]
    if f.ready then return true end
    if f.failed then return false end
    local now = os.clock()
    -- (looks counted, not seconds: 15 s that passed in a load, with nothing looked at, gave the gun up for good; review
    -- 2026-12-21)
    if coop8_weapons_file_giveup(f.looks) then f.failed = true log("couldn't load " .. path) return false end
    if now - f.t < 0.25 and now >= f.t then return false end
    f.t = now
    local me = player()
    local folder = me and safe(me.call, me, "get_Folder")
    local create = sdk.find_type_definition("via.GameObject"):get_method("create(System.String, via.Folder)")
    local go = folder and create:call(nil, "coop8_friend_gunprobe", folder)
    if not go then return false end
    f.looks = (f.looks or 0) + 1
    go = go:add_ref()
    pcall(function()
        go:call("set_DrawSelf", false)
        local m = go:call("createComponent(System.Type)", sdk.typeof("via.render.Mesh"))
        m:call("setMesh", f.r:create_holder("via.render.MeshResourceHolder"))
        local js = go:call("get_Transform"):call("get_Joints")
        f.ready = js ~= nil and #coop8_elements(js) > 0
    end)
    pcall(go.call, go, "destroy", go)
    return f.ready
end
-- a model at rest: mesh, material, a Motion with nothing to play (its joints in their resting place) and skinning
local function rest_model_(name, path, folder)
    local create = sdk.find_type_definition("via.GameObject"):get_method("create(System.String, via.Folder)")
    local go = create:call(nil, name, folder)
    if not go then return nil end
    go = go:add_ref(); safe(go.call, go, ".ctor")
    safe(go.call, go, "set_DrawSelf", false)
    local m = go:call("createComponent(System.Type)", sdk.typeof("via.render.Mesh"))
    if m then
        m = m:add_ref(); safe(m.call, m, ".ctor()")
        local r = sdk.create_resource("via.render.MeshResource", path .. ".mesh"); r:add_ref()
        local h = r:create_holder("via.render.MeshResourceHolder"); h:add_ref()
        local mr = sdk.create_resource("via.render.MeshMaterialResource", path .. ".mdf2"); mr:add_ref()
        local mh = mr:create_holder("via.render.MeshMaterialResourceHolder"); mh:add_ref()
        m:call("setMesh", h); m:call("set_Material", mh)
        safe(m.call, m, "set_DrawDefault", true); safe(m.call, m, "set_DrawShadowCast", true)
    end
    local mo = go:call("createComponent(System.Type)", sdk.typeof("via.motion.Motion"))
    if mo then mo = mo:add_ref(); safe(mo.call, mo, ".ctor()") end
    local cs = go:call("createComponent(System.Type)", sdk.typeof("via.render.ComputeSkinning"))
    if cs then cs = cs:add_ref(); safe(cs.call, cs, ".ctor()") end
    safe(go.call, go, "set_UpdateSelf", true)
    return go
end
-- (a failure leaves nothing behind, and the file isn't tried again)
local function rest_model(name, path, folder)
    local ok, go = pcall(rest_model_, name, path, folder)
    if ok and go then return go end
    if W.files[path] then W.files[path].failed = true end
    log("couldn't make the model " .. path .. ": " .. tostring(go))
    return nil
end

coop8_weapons_file_ready, coop8_weapons_rest_model = file_ready, rest_model      -- (coop8_rocket.lua's too)

local OLD_F = W.F
local F = { go = nil, sig = nil, info = nil, cache = {} }
W.F = F
local function park_gun()          -- hide the model in hand (it stays in the cache)
    if F.go then pcall(F.go.call, F.go, "set_DrawSelf", false) end
    F.go, F.fx, F.snd, F.motion, F.posed, F.entry = nil, nil, nil, nil, false, nil
end
local function destroy_all(f)      -- script reload only
    if not f then return end
    for _, e in pairs(f.cache or {}) do if e.go then pcall(e.go.call, e.go, "destroy", e.go) end end
    if f.go and not f.cache then pcall(f.go.call, f.go, "destroy", f.go) end
    f.cache, f.go = {}, nil
end
local function build_gun(info)
    park_gun()
    local key = info.name .. " " .. info.path
    local e = F.cache[key]
    if e and coop8_alive(e.go) then
        F.go, F.fx, F.snd, F.motion, F.posed, F.clip, F.entry = e.go, e.fx, e.snd, e.motion, e.posed, e.clip, e
        F.try, F.no_pose_said, F.asked = 0, nil, nil
        set_parts(F.go, (W.parts or {})[info.name])
        return
    end
    local me = player()
    local folder = me and safe(me.call, me, "get_Folder")
    if not folder then return end
    local create = sdk.find_type_definition("via.GameObject"):get_method("create(System.String, via.Folder)")
    local go = create:call(nil, "coop8_friend_weapon", folder)
    if not go then log("couldn't create the friend's weapon") return end
    go = go:add_ref(); safe(go.call, go, ".ctor")
    safe(go.call, go, "set_DrawSelf", false)
    local m = go:call("createComponent(System.Type)", sdk.typeof("via.render.Mesh"))
    if m then
        m = m:add_ref(); safe(m.call, m, ".ctor()")
        local mpath = info.path
        local r = sdk.create_resource("via.render.MeshResource", mpath .. ".mesh"); r:add_ref()
        local h = r:create_holder("via.render.MeshResourceHolder"); h:add_ref()
        local mr = sdk.create_resource("via.render.MeshMaterialResource", mpath .. ".mdf2"); mr:add_ref()
        local mh = mr:create_holder("via.render.MeshMaterialResourceHolder"); mh:add_ref()
        m:call("setMesh", h); m:call("set_Material", mh)
        safe(m.call, m, "set_DrawDefault", true); safe(m.call, m, "set_DrawShadowCast", true)
    end
    -- The gun is a skinned model (slide, hammer...): without a skeleton posed by a clip it doesn't show (first try,
    -- 2026-11-27: drawn, every part on, at the hand joint, and nothing on screen). Like the friend's body, it gets a
    -- Motion with the gun's own motion bank and joint map, borrowed from this game's copy of the same gun (our
    -- "ri3046_Inventory" when the friend holds the handgun), and that copy's current clip (5 = idle in hand).
    local src = nil
    for _, mo in ipairs(find_all("via.motion.Motion")) do
        local g2 = safe(mo.call, mo, "get_GameObject")
        if g2 and safe(g2.call, g2, "get_Name") == info.name and g2:get_address() ~= go:get_address() then src = mo break end
    end
    local R = (W.res or {})[info.name] or {}
    if W.force_paths then src = nil end           -- test switch: build from the friend's paths even when we own the gun
    local bank = src and safe(src.call, src, "get_MotionBankAsset")
    local jm_path = nil
    if not bank and R.bank then
        -- we don't own this gun: its motion bank and joint map by path (the friend sent them, "wres")
        local r = sdk.create_resource("via.motion.MotionBankResource", R.bank)
        if r then r:add_ref() bank = r:create_holder("via.motion.MotionBankResourceHolder") if bank then bank:add_ref() end end
        jm_path = R.jmap
        src = nil
    end
    if bank then
      do
        local mo = go:call("createComponent(System.Type)", sdk.typeof("via.motion.Motion"))
        if mo then
            mo = mo:add_ref(); safe(mo.call, mo, ".ctor()")
            local tl = sdk.create_instance("via.motion.TreeLayer"):add_ref(); safe(tl.call, tl, ".ctor")
            mo:call("setLayerCount", 1); mo:call("setLayer", 0, tl)
            local db = sdk.create_instance("via.motion.DynamicMotionBank")
            if db then db = db:add_ref(); safe(db.call, db, ".ctor"); safe(mo.call, mo, "setDynamicMotionBankCount", 1); safe(mo.call, mo, "setDynamicMotionBank", 0, db) end
            safe(bank.add_ref, bank); mo:call("set_MotionBankAsset", bank)
            local jm = src and safe(src.call, src, "get_JointMap") or nil
            if not jm and jm_path then
                local r = sdk.create_resource("via.motion.JointMapResource", jm_path)
                if r then r:add_ref() jm = r:create_holder("via.motion.JointMapResourceHolder") end
            end
            if jm then safe(jm.add_ref, jm); safe(mo.call, mo, "set_JointMap", jm) end
            safe(mo.call, mo, "setupMotionBank")
            local sl = src and safe(src.call, src, "getLayer", 0) or nil
            local clip = sl and safe(sl.call, sl, "get_MotionID") or 5
            if clip == nil or clip >= 4294967295 then clip = 5 end
            F.motion, F.clip, F.posed, F.try, F.no_pose_said, F.asked = mo, clip, false, 0, nil, nil
        end
      end
    end
    if bank then
        -- Muzzle flash / smoke: our copy of the gun's effect manager doesn't update while that gun is stowed (40
        -- requests, nothing on screen, 2026-11-27), so this model gets its own ObjectEffectManager with the same
        -- effect data (the stowed copy's DataContainer prefab, e.g. vfx/provider/epv_ResouceItem/epv_ri3XXX/
        -- epv_ri3046/epvc_0005_ri3046_00.pfb; setting the field loads it within a frame).
        local sfx = nil
        for _, c in ipairs(find_all("via.effect.script.ObjectEffectManager")) do
            local g2 = safe(c.call, c, "get_GameObject")
            if g2 and safe(g2.call, g2, "get_Name") == info.name and g2:get_address() ~= go:get_address() then sfx = c break end
        end
        if W.force_paths then sfx = nil end
        local pf = sfx and safe(sfx.get_field, sfx, "DataContainer")
        local pf_path = sfx and safe(sfx.get_field, sfx, "DataContainerPath") or R.fx
        if not pf and R.fx then
            -- by path: a via.Prefab of our own pointing at the friend's gun's effect data
            pf = safe(sdk.create_instance, "via.Prefab")
            if pf then pf = pf:add_ref() pcall(pf.call, pf, "set_Path", R.fx) pcall(pf.call, pf, "set_Standby", true) end
        end
        if pf then
            local fx = go:call("createComponent(System.Type)", sdk.typeof("via.effect.script.ObjectEffectManager"))
            if fx then
                fx = fx:add_ref(); safe(fx.call, fx, ".ctor()")
                safe(pf.add_ref, pf)
                pcall(fx.set_field, fx, "DataContainer", pf)
                pcall(fx.set_field, fx, "DataContainerPath", pf_path)
                F.fx = fx
            end
        end
        -- Sounds: with no copy of this gun here, the model gets a sound container of its own with the friend's gun's
        -- sound files (Molded Together's recipe: set the assets, switch it off and on, awake() and start()).
        F.snd = nil
        if (W.force_paths or not container(info.name)) and R.snd then
            local wc = go:call("createComponent(System.Type)", sdk.typeof("app.WwiseContainerApp"))
            if wc then
                wc = wc:add_ref(); safe(wc.call, wc, ".ctor()")
                local list = {}
                for p2 in R.snd:gmatch("[^;]+") do list[#list + 1] = p2 end
                safe(wc.call, wc, "setContainableAssetCount", #list)
                for i, p2 in ipairs(list) do
                    local r = sdk.create_resource("via.wwise.ContainableResource", p2)
                    local h = r and r:add_ref() and r:create_holder("via.wwise.ContainableResourceHolder")
                    if h then h:add_ref() safe(wc.call, wc, "setContainableAsset", i - 1, h) end
                end
                safe(wc.call, wc, "set_Enabled", false); safe(wc.call, wc, "set_Enabled", true)
                safe(wc.call, wc, "awake"); safe(wc.call, wc, "start")
                F.snd = wc
            end
        end
        local cs = go:call("createComponent(System.Type)", sdk.typeof("via.render.ComputeSkinning"))
        if cs then cs = cs:add_ref(); safe(cs.call, cs, ".ctor()") end
    else
        -- No motion bank at all (the knife, ri3022: a Motion with no bank and 2 joints). Its skinned mesh needs a
        -- Motion to put the joints in their resting pose, and skinning, or it doesn't render (knife model drawn at
        -- the hand, nothing on screen, 2026-11-27): a bare Motion and ComputeSkinning, nothing to play.
        local mo = go:call("createComponent(System.Type)", sdk.typeof("via.motion.Motion"))
        if mo then mo = mo:add_ref(); safe(mo.call, mo, ".ctor()") end
        local cs2 = go:call("createComponent(System.Type)", sdk.typeof("via.render.ComputeSkinning"))
        if cs2 then cs2 = cs2:add_ref(); safe(cs2.call, cs2, ".ctor()") end
        F.motion, F.posed = nil, true
    end
    safe(go.call, go, "set_UpdateSelf", true)
    F.go = go
    set_parts(go, (W.parts or {})[info.name])
    F.entry = { go = go, fx = F.fx, snd = F.snd, motion = F.motion, posed = F.posed, clip = F.clip }
    F.cache[key] = F.entry
    log("friend's weapon built: " .. info.path
        .. (bank and (src and " (borrowed from our copy)" or " (from the friend's paths)") or " (no skeleton)")
        .. (F.fx and ", effects" or "") .. (F.snd and ", own sound container" or ""))
end
local change = nil
for _, m in ipairs(sdk.find_type_definition("via.motion.TreeLayer"):get_methods()) do
    if m:get_name() == "changeMotion" and #(m:get_param_types() or {}) == 6 then change = m end
end
-- pose the gun once its bank is active (the friend's body does the same)
-- (playtest 2026-12-19: the Dragoon and the USM-AI never showed) A gun built from the friend's paths may have no clip 5:
-- the USM-AI's bank (ri3117.motbank) has clips 2, 4, 10, 20, the Dragoon's (ri3113.motbank) 10 and 20 (bot B, one id a
-- frame). Its clip is tried first, then these; another clip than its own is held at its first frame (a gun at rest,
-- whatever the clip does after). Posed = in the frame after the change, the layer plays the clip asked for (its id,
-- EndFrame > 0): the id changes at once even for a clip the bank hasn't, EndFrame only a frame later (bot B: read in
-- the same frame, the Gyrojet "played" clip 4, which it hasn't, on clip 5's EndFrame).
local POSE_TRY = { 4, 2, 10, 20, 0, 1, 3 }
function coop8_weapons_pose_try(own, i)
    if i <= 0 then return own end
    local n = 0
    for _, c in ipairs(POSE_TRY) do
        if c ~= own then n = n + 1 if n == i then return c end end
    end
    return nil
end
local function pose_gun()
    if not F.motion or F.posed or not change then return end
    local active = tonumber(safe(F.motion.call, F.motion, "getActiveMotionBankCount") or 0) or 0
    if active <= 0 then return end
    local layer = safe(F.motion.call, F.motion, "getLayer", 0)
    if not layer then return end
    F.try = F.try or 0
    if F.asked then                                -- the clip asked for last frame: does it play?
        local clip = F.asked
        F.asked = nil
        local endf = tonumber(safe(layer.call, layer, "get_EndFrame") or 0) or 0
        if endf > 0 and safe(layer.call, layer, "get_MotionID") == clip then
            safe(layer.call, layer, "set_Speed", clip == F.clip and 1.0 or 0.0)
            local own = clip == F.clip
            F.posed, F.clip = true, clip
            if F.entry then F.entry.posed, F.entry.clip = true, clip end
            log("friend's weapon posed (clip " .. clip .. (own and "" or ", its bank has no clip 5: held still") .. ")")
            return
        end
    end
    local clip = coop8_weapons_pose_try(F.clip, F.try)
    if clip == nil then
        if not F.no_pose_said then F.no_pose_said = true log("friend's weapon: no clip of its bank plays here: not shown") end
        return
    end
    F.try = F.try + 1
    if pcall(change.call, change, layer, 0, clip, 0.0, 0.0, 2, 0) then F.asked = clip end
end
local function qmul(a, b)
    return Quaternion.new(a.w * b.w - a.x * b.x - a.y * b.y - a.z * b.z, a.w * b.x + a.x * b.w + a.y * b.z - a.z * b.y,
        a.w * b.y - a.x * b.z + a.y * b.w + a.z * b.x, a.w * b.z + a.x * b.y - a.y * b.x + a.z * b.w)
end
local function qrot(q, x, y, z)       -- rotate a vector by a quaternion
    local ix = q.w * x + q.y * z - q.z * y
    local iy = q.w * y + q.z * x - q.x * z
    local iz = q.w * z + q.x * y - q.y * x
    local iw = -q.x * x - q.y * y - q.z * z
    return ix * q.w + iw * -q.x + iy * -q.z - iz * -q.y, iy * q.w + iw * -q.y + iz * -q.x - ix * -q.z, iz * q.w + iw * -q.z + ix * -q.y - iy * -q.x
end
-- where the friend's gun is (its joint on their body), or nil
local function friend_gun_pose()
    local root, shown = nil, false
    if coop8_ghost_body then root, shown = coop8_ghost_body() end
    if not root or not F.info then return nil end
    local tr = safe(root.call, root, "get_Transform")
    local j = tr and safe(tr.call, tr, "getJointByName", F.info.joint)
    -- (a joint this body doesn't have: the right hand, as every gun was put before; audit 2026-12-18)
    if not j and tr and F.info.joint ~= "R_Wep" then j = safe(tr.call, tr, "getJointByName", "R_Wep") end
    local jp = j and safe(j.call, j, "get_Position")
    local jr = j and safe(j.call, j, "get_Rotation")
    if not jp or not jr then return nil end
    local i = F.info
    local ox, oy, oz = qrot(jr, i.lx, i.ly, i.lz)
    return Vector3f.new(jp.x + ox, jp.y + oy, jp.z + oz), qmul(jr, Quaternion.new(i.qw, i.qx, i.qy, i.qz)), shown
end
-- not while a load or scene change runs: the models we made go with it, and every call on one that has gone is an engine
-- exception line (35 a load from hiding the back model each frame, t_load_quiet.py 2026-11-30)
local function steady()
    if coop8_in_play and not coop8_in_play() then return false end
    local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
    return not (stm and safe(stm.call, stm, "get_isRunningTransition") == true)
end
local function move_gun()
    if not steady() then return end
    -- our player object changed (a load made a new one): the models we kept went with the old one, in hand or not.
    -- Before, only the model in hand noticed (below), and a cached one was found dead by get_Transform throwing
    -- (review M8, 2026-11-29). No player for a moment is no change (review 2026-11-30); any model still there at a
    -- change is hidden (left in place, as models are never destroyed during play) and forgotten.
    local me = player()
    local pk = me and safe(me.get_address, me) or nil
    if pk ~= nil and pk ~= F.player_key then
        if F.player_key ~= nil and (F.go or next(F.cache)) then
            for _, e in pairs(F.cache) do
                if coop8_alive(e.go) then pcall(e.go.call, e.go, "set_DrawSelf", false) end
            end
            if coop8_alive(F.go) then pcall(F.go.call, F.go, "set_DrawSelf", false) end
            F.go, F.fx, F.snd, F.motion, F.posed, F.entry = nil, nil, nil, nil, false, nil
            F.cache = {}
            for _, f in pairs(W.files) do f.failed, f.looks = nil, 0 end          -- (another try at a file given up)
            if F.info then F.lost_t = os.clock() end
            log("friend's weapon: our player changed (a load): models kept are gone, built again once in play")
        end
        F.player_key = pk
    end
    if not F.go then
        -- built again after a load took it away (below), once we're in play, at most every 5 s
        if F.info and F.lost_t and (coop8_in_play == nil or coop8_in_play()) and os.clock() - F.lost_t > 5 then
            F.lost_t = os.clock()
            log("friend's weapon: building it again after a load")
            build_gun(F.info)
        end
        return
    end
    local tr = coop8_alive(F.go) and safe(F.go.call, F.go, "get_Transform")
    if not tr then
        -- A load (title screen -> save) destroys every object it didn't make: ours too. Calling it each frame then
        -- threw twice per frame (bot B, 2026-11-28 19:06: 3300 "InvalidOperationException ... set_DrawSelf").
        F.go, F.fx, F.snd, F.motion, F.posed, F.entry = nil, nil, nil, nil, false, nil
        F.cache = {}                   -- the load destroyed every model we kept
        F.lost_t = os.clock()
        log("friend's weapon was taken away by a load: built again once in play")
        return
    end
    pose_gun()
    local pos, rot, shown = friend_gun_pose()
    if not pos then safe(F.go.call, F.go, "set_DrawSelf", false) return end
    if tr then pcall(tr.call, tr, "set_Position", pos) pcall(tr.call, tr, "set_Rotation", rot) end
    safe(F.go.call, F.go, "set_DrawSelf", shown == true and F.posed == true)
end

-- Our stowed long gun, for the friend's view of our back: the first shotgun / rifle... we own that isn't in hand.
--   wback <mesh path>   ("wback -": none), sent when it changes and again every 10 s (like wequip)
local back_sent, back_t, back_sent_t = nil, 0, 0
local function poll_back(now)
    if now - back_t < 1.0 then return end
    back_t = now
    local im = sdk.get_managed_singleton("app.InventoryManager")
    local inv = im and safe(im.call, im, "get_activeInventory")
    local items = inv and safe(inv.call, inv, "get_items")
    local path = nil
    for i = 0, (items and safe(items.call, items, "get_Count") or 0) - 1 do
        local it = safe(items.call, items, "get_Item", i)
        local tn = it and safe(function() return it:get_type_definition():get_name() end)
        if tn == "WeaponGunCore" then
            local wgo = safe(it.get_field, it, "<owner>k__BackingField")
            if wgo and safe(wgo.get_address, wgo) ~= my.addr then
                local mesh = safe(wgo.call, wgo, "getComponent(System.Type)", sdk.typeof("via.render.Mesh"))
                local mr = mesh and safe(mesh.call, mesh, "getMesh")
                local p = mr and safe(mr.call, mr, "get_ResourcePath")
                if p and LONG[gun_kind(p) or ""] then path = p:gsub("%.mesh$", "") my.back_go = wgo break end
            end
        end
    end
    if not path then my.back_go = nil end
    my.back_path = path
    my.back_parts = path and off_parts(my.back_go) or nil
    local v = path and (path .. " " .. my.back_parts) or "-"
    if v ~= back_sent or now - back_sent_t > 10 then
        back_sent_t = now
        if v ~= back_sent then log("our stowed long gun: " .. v) end
        back_sent = v
        if coop8_send_event then coop8_send_event("wback " .. v) end
    end
end

-- The friend's stowed long gun on their back, slung across it: the gun's grip end
-- low on the right, its barrel (the model's +Z) up over the left shoulder, flat on the back (its side, +X, facing
-- back), against it. Placed from Spine_2 in the body's frame (+X left, +Y up, +Z forward). Not at the B_Wep
-- joint: that hung Ethan's shotgun barrel down at his left side, 6-10 cm behind his middle, inside his body (bot B
-- 2026-11-30), and Chris in his coat or gear and Heisenberg have none. Hidden while they hold it and while their body is
-- hidden.
local BACK_OFS = { -0.18, -0.22, -0.14, w = 0.6230, x = -0.3345, y = 0.6230, z = 0.3345 }   -- (14 cm behind: 19 stood off Chris's coat, owner)
local OLD_BACK = W.BACK
local BACK = { path = nil, go = nil, built = nil, cache = {} }
-- where the stowed gun hangs on the friend's body (root): its Spine_2 joint, the body's turn
local function back_pose(root)
    local tr = safe(root.call, root, "get_Transform")
    local s = tr and safe(tr.call, tr, "getJointByName", "Spine_2")
    local sp, rq = s and safe(s.call, s, "get_Position"), tr and safe(tr.call, tr, "get_Rotation")
    if not (sp and rq) then return nil end
    local ox, oy, oz = qrot(rq, BACK_OFS[1], BACK_OFS[2], BACK_OFS[3])
    return Vector3f.new(sp.x + ox, sp.y + oy, sp.z + oz), qmul(rq, Quaternion.new(BACK_OFS.w, BACK_OFS.x, BACK_OFS.y, BACK_OFS.z))
end
W.BACK = BACK
local function move_back(now)
    if not steady() then return end
    local root, shown = nil, false
    if coop8_ghost_body then root, shown = coop8_ghost_body() end
    -- our player object changed (a load): the models went with the old one; forgotten without calling them (each call
    -- on a gone object is an engine exception line: t_load_quiet.py)
    if BACK.pk ~= F.player_key then BACK.pk, BACK.go, BACK.built, BACK.cache, BACK.parts_on = F.player_key, nil, nil, {}, nil end
    if BACK.go and not coop8_alive(BACK.go) then          -- (its folder went away under the same player: built again)
        if BACK.built then BACK.cache[BACK.built] = nil end
        BACK.go, BACK.built, BACK.parts_on = nil, nil, nil
    end
    local want = BACK.path
    local in_hand = F.info ~= nil and BACK.path ~= nil and F.info.path == BACK.path
    if not root or not shown or not want or in_hand then
        if BACK.go then pcall(BACK.go.call, BACK.go, "set_DrawSelf", false) end
        return
    end
    if BACK.built ~= want then
        if BACK.go then pcall(BACK.go.call, BACK.go, "set_DrawSelf", false) end
        if not BACK.cache[want] and not file_ready(want) then return end      -- (until it has loaded)
        BACK.go, BACK.built = BACK.cache[want], want
        if not BACK.go then
            if coop8_in_play and not coop8_in_play() then BACK.built = nil return end
            local me = player()
            local folder = me and safe(me.call, me, "get_Folder")
            if not folder then BACK.built = nil return end
            BACK.go = rest_model("coop8_friend_backgun", want, folder)
            BACK.cache[want] = BACK.go
            log("friend's stowed gun on their back: " .. want)
        end
        BACK.parts_on = nil
        return
    end
    if not BACK.go then return end
    local pk = want .. " " .. (BACK.parts or "-")            -- the gun's upgrade parts as the friend has them
    if BACK.parts_on ~= pk then
        BACK.parts_on = pk
        set_parts(BACK.go, BACK.parts or "-")
    end
    local pos, rot = back_pose(root)
    local gtr = safe(BACK.go.call, BACK.go, "get_Transform")
    if not (pos and rot and gtr) then pcall(BACK.go.call, BACK.go, "set_DrawSelf", false) return end
    pcall(gtr.call, gtr, "set_Position", pos)
    pcall(gtr.call, gtr, "set_Rotation", rot)
    pcall(BACK.go.call, BACK.go, "set_DrawSelf", true)
end

-- Our stowed long gun in third person while our character shows (coop8_ghost_self_state): slung on our back as the
-- friend sees it, our real gun with its upgrade parts (owner 2026-11-30: "the correct guns also show on the players
-- back when stored"; "not the guns I actually have"); the game's model of it is switched off meanwhile. The gun in
-- hand is the game's own: our character's body follows our player's joints, so it is in their hand. Switched back
-- when our character goes (Ethan, first person, a cutscene).
local MINE = { cache = {}, off = {}, parts_on = {} }
W.MINE_OLD, W.MINE = W.MINE, MINE
local function mine_restore()
    for m in pairs(MINE.off) do if coop8_alive(m) then pcall(m.call, m, "set_Enabled", true) end end
    MINE.off = {}
    for _, go in pairs(MINE.cache) do if coop8_alive(go) then pcall(go.call, go, "set_DrawSelf", false) end end
end
local function mine_model(path, folder)
    local go = MINE.cache[path]
    if go and not coop8_alive(go) then go, MINE.cache[path] = nil, nil end
    if not go then
        if not file_ready(path) then return nil end
        go = rest_model("coop8_self_weapon", path, folder)
        MINE.cache[path] = go
    end
    return go
end
local function mine_off(go, used)
    local m = go and safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.render.Mesh"))
    if not m then return end
    used[m] = true
    if MINE.off[m] then
        if safe(m.call, m, "get_Enabled") ~= false then pcall(m.call, m, "set_Enabled", false) end
    elseif safe(m.call, m, "get_Enabled") ~= false then          -- (one the game has off is the game's: left alone)
        pcall(m.call, m, "set_Enabled", false)
        MINE.off[m] = true
    end
end
local function move_mine(now)
    if not steady() then return end
    if MINE.pk ~= F.player_key then          -- (a load: the models and our stowed gun's object went with the old player)
        MINE.pk, MINE.cache, MINE.off, MINE.parts_on, MINE.active = F.player_key, {}, {}, {}, false
        my.back_go, my.back_path, my.back_parts = nil, nil, nil     -- (poll_back finds it again; review 2026-11-30)
    end
    local st = coop8_ghost_self_state and coop8_ghost_self_state()
    local c = st and st.key and st.shown and coop8_look_by_key and coop8_look_by_key(st.key) or nil   -- (not in a cutscene)
    if not (c and c.parts) then if MINE.active then MINE.active = false mine_restore() end return end
    MINE.active = true
    local me = player()
    local folder = me and safe(me.call, me, "get_Folder")
    local mtr = me and safe(me.call, me, "get_Transform")
    if not (folder and mtr) then return end
    local used, drawn = {}, {}
    local bgo = my.back_go and my.back_go ~= my.go and coop8_alive(my.back_go) and my.back_go or nil
    -- (drawn into a hand since poll_back last looked: not ours to hide or copy, review 2026-11-30: it was invisible
    -- in hand for up to a second, our copy still on the back)
    -- (Transform.get_ParentJoint gives the joint's name, a string: bots A and B 2026-11-30; review 2026-11-30, this
    -- check never fired while it asked the string for a name)
    local pj = bgo and safe(function() return bgo:call("get_Transform"):call("get_ParentJoint") end)
    if type(pj) == "userdata" then pj = safe(pj.call, pj, "get_Name") end
    if pj == "R_Wep" or pj == "L_Wep" then bgo = nil end
    local model = bgo and my.back_path and mine_model(my.back_path, folder)
    if model then
        mine_off(bgo, used)
        local pk = my.back_parts or "-"
        if MINE.parts_on[model] ~= pk then MINE.parts_on[model] = pk set_parts(model, pk) end
        local s = safe(mtr.call, mtr, "getJointByName", "Spine_2")
        local sp, rq = s and safe(s.call, s, "get_Position"), safe(mtr.call, mtr, "get_Rotation")
        local mt = sp and rq and safe(model.call, model, "get_Transform")
        if mt then
            local ox, oy, oz = qrot(rq, BACK_OFS[1], BACK_OFS[2], BACK_OFS[3])
            pcall(mt.call, mt, "set_Position", Vector3f.new(sp.x + ox, sp.y + oy, sp.z + oz))
            pcall(mt.call, mt, "set_Rotation", qmul(rq, Quaternion.new(BACK_OFS.w, BACK_OFS.x, BACK_OFS.y, BACK_OFS.z)))
            drawn[model] = true
        end
    end
    for m in pairs(MINE.off) do if not used[m] then if coop8_alive(m) then pcall(m.call, m, "set_Enabled", true) end MINE.off[m] = nil end end
    for _, go in pairs(MINE.cache) do
        local want = drawn[go] == true
        if coop8_alive(go) and safe(go.call, go, "get_DrawSelf") ~= want then pcall(go.call, go, "set_DrawSelf", want) end
    end
end

local req_effect = nil
for _, mm in ipairs(sdk.find_type_definition("via.effect.script.ObjectEffectManager"):get_methods()) do
    local ps = mm:get_param_types()
    if mm:get_name() == "requestEffect" and #ps == 6 and ps[2]:get_full_name() == "via.vec3" then req_effect = mm end
end
local function effect_manager(name)
    for _, c in ipairs(find_all("via.effect.script.ObjectEffectManager")) do
        local go = safe(c.call, c, "get_GameObject")
        if go and safe(go.call, go, "get_Name") == name then return c end
    end
end
local function eff_id(container, element)
    local v = ValueType.new(sdk.find_type_definition("via.effect.script.EffectID"))
    v:set_field("DataContainerIndex", -1)
    v:set_field("ContainerID", container)
    v:set_field("ElementID", element)
    return v
end
-- (audit 2026-12-18) the game's "no effect" is -1: such a pair isn't asked for, and the line is still taken
function coop8_weapons_parse_shot(text)
    local sn, fc, fe, sc, se = tostring(text):match("^wshot (%S+) (%-?%d+) (%-?%d+) (%-?%d+) (%-?%d+)$")
    if not sn then return nil end
    return sn, tonumber(fc), tonumber(fe), tonumber(sc), tonumber(se)
end
function coop8_weapons_effect_playable(c, e) return c ~= nil and e ~= nil and c >= 0 and e >= 0 end
local function play_friend_shot(name, fc, fe, sc, se)
    if not req_effect or not steady() or not coop8_alive(F.go) then return end
    local mgr = F.fx or effect_manager(name)
    if not mgr then return end
    local tr = safe(F.go.call, F.go, "get_Transform")
    local j = tr and safe(tr.call, tr, "getJointByName", "vfx_muzzle")
    local pos = (j and safe(j.call, j, "get_Position")) or (tr and safe(tr.call, tr, "get_Position"))
    local rot = (j and safe(j.call, j, "get_Rotation")) or (tr and safe(tr.call, tr, "get_Rotation"))
    if not pos or not rot then return end
    if coop8_weapons_effect_playable(fc, fe) then pcall(req_effect.call, req_effect, mgr, eff_id(fc, fe), pos, rot, nil, nil, nil) end
    if coop8_weapons_effect_playable(sc, se) then pcall(req_effect.call, req_effect, mgr, eff_id(sc, se), pos, rot, nil, nil, nil) end
    W.flashes = (W.flashes or 0) + 1
end

local function play_friend_sound(name, id)
    local c = (F.snd and F.info and F.info.name == name and F.snd) or container(name)
    if not c or not trigger_at then
        if not W.missing[name] then W.missing[name] = true log("no sound container " .. name .. " here (this game doesn't own that weapon)") end
        return
    end
    local pos = friend_gun_pose()
    if not pos then
        local s = coop8_friend_pos and coop8_friend_pos(os.clock())
        if not s then return end
        pos = Vector3f.new(s.px, s.py + 1.3, s.pz)
    end
    playing_until = os.clock() + 0.05
    local ok = pcall(trigger_at.call, trigger_at, c, id, pos, nil)
    playing_until = 0
    W.played = W.played + 1
    if not ok then log("trigger failed: " .. name .. " " .. id) end
end

-- Friend k's things of this script (parties of up to 4, 2026-12-22: coop8_use in coop8_ghost.lua): their gun, the one on
-- their back, their guns' parts and the body their pose is on.
if coop8_slot_swaps then
    for _, o in pairs(coop8_slot_data.weapons or {}) do            -- (a reload: the previous copy's models)
        if o.F ~= OLD_F then destroy_all(o.F) end
        for _, go in pairs(o.BACK and o.BACK.cache or {}) do if coop8_alive(go) then pcall(go.call, go, "destroy", go) end end
    end
    coop8_slot_data.weapons = {}
    coop8_slot_swaps.weapons = function(from, to)
        local all = coop8_slot_data.weapons
        all[from] = { F = F, BACK = BACK, parts = W.parts, pose_root = W.pose_root }
        local s = all[to] or { F = { cache = {} }, BACK = { cache = {} }, parts = {} }
        F, BACK, W.parts, W.pose_root = s.F, s.BACK, s.parts, s.pose_root
        W.F, W.BACK = F, BACK
    end
    W.left = W.left or {}                       -- the models of friends who left, for the next reload to take away
    for _, go in ipairs(W.left) do if coop8_alive(go) then pcall(go.call, go, "destroy", go) end end
    W.left = {}
    coop8_slot_drops.weapons = function()       -- gone: their models hidden (never destroyed in play)
        local function put(go)
            if not coop8_alive(go) then return end
            pcall(go.call, go, "set_DrawSelf", false)
            W.left[#W.left + 1] = go
        end
        for _, e in pairs(F.cache) do put(e.go) end
        for _, go in pairs(BACK.cache) do put(go) end
    end
    for _, w in ipairs({ "wequip", "wres", "wparts", "wback", "wpose", "wlegs", "wext", "wjack", "wshot", "wsnd" }) do coop8_ev_any[w] = true end
end
coop8_event_handlers = coop8_event_handlers or {}
coop8_event_handlers[#coop8_event_handlers + 1] = function(text)
    if coop8_weapons_gen ~= GEN then return end
    local sn, fc, fe, sc, se = coop8_weapons_parse_shot(text)
    if sn then play_friend_shot(sn, fc, fe, sc, se) return end
    local n, id = text:match("^wsnd (%S+) (%d+)$")
    if n then play_friend_sound(n, tonumber(id)) return end
    if text == "wjack -" then if coop8_ghost_jack then coop8_ghost_jack(nil) end return end
    local jk, jb, jc, jp = text:match("^wjack (%S+) (%d+) (%d+) ?(%S*)$")
    if jk then
        -- The event's clip list, by the path the friend's game sends (loaded there). From a game before v0.5.6 (no
        -- path): the path of the same jack's list here - usable only if this game has loaded it too, i.e. used that
        -- event since its last load (2026-12-01: a list asked for by its scene spelling never loads).
        local path = jp ~= "" and jp or nil
        if not path then
            local cands = {}
            for _, j in ipairs(find_all("via.motion.MotionJackFsm2")) do
                pcall(function()
                    local go = j:call("get_GameObject")
                    local p = go:call("get_Transform"):call("get_Position")
                    cands[#cands + 1] = { key = jack_id(go), name = go:call("get_Name"):gsub("%s", "_"), x = p.x, y = p.y, z = p.z, j = j }
                end)
            end
            local s = coop8_friend_pos and coop8_friend_pos(os.clock())
            local c = match_jack(jk, cands, s and s.px, s and s.py, s and s.pz)
            if c then
                pcall(function()
                    for i = 0, (c.j:call("getActiveMotionBankCount") or 0) - 1 do
                        local ab = c.j:call("getActiveMotionBank", i)
                        if ab and ab:call("get_BankID") == tonumber(jb) then
                            local ml = ab:call("get_MotionList")
                            path = ml and ml:call("get_ResourcePath")
                            break
                        end
                    end
                end)
            end
        end
        -- (a moving controller - a grab's - is named, not placed, in the body's key; the placed one, jk, goes along for
        -- the body's same-move rule: hidden while we're in a move the friend has been in, coop8_ghost.lua same_move)
        local body_key = (jk:match("^(.-)@") or jk) .. "#" .. jb
        if coop8_ghost_jack then coop8_ghost_jack(body_key, path, tonumber(jc), jk) end
        if not path and not (W.missing_jack or {})[jk] then
            W.missing_jack = W.missing_jack or {} W.missing_jack[jk] = true
            log("the friend's " .. jk .. " isn't loaded here: their body keeps walking")
        end
        return
    end
    if text == "wext -" then if coop8_ghost_ext then coop8_ghost_ext(nil) end return end
    local xp, xb, xc = text:match("^wext (%S+) (%d+) (%d+)$")
    if xp then if coop8_ghost_ext then coop8_ghost_ext(xp, tonumber(xb), tonumber(xc)) end return end
    -- (audit 2026-12-18) while the friend is down their body's pose is coop8_revive.lua's (sitting, held on a frame):
    -- their own leg clips would take the hold off, and the body stood up for up to a second
    if text:sub(1, 6) == "wlegs " and coop8_revive and coop8_revive.friend_down then return end
    if text == "wlegs -" then if coop8_ghost_legs then coop8_ghost_legs(nil) end return end
    -- (the blend is optional: a v0.5.5 game sends none, and the body takes its 4 frames)
    local lc, lbt, lrest = text:match("^wlegs (%d+) (%d+)(.*)$")
    if lc then
        local bf, bc, bm = lrest:match("^ ([%d%.]+) (%d) (%d)$")
        if coop8_ghost_legs then
            coop8_ghost_legs(tonumber(lc), tonumber(lbt), nil, tonumber(bf), tonumber(bc), tonumber(bm))
        end
        return
    end
    if text == "wpose -" then F.pose = nil if coop8_ghost_upper then coop8_ghost_upper(nil) end return end
    local pc, pbt = text:match("^wpose (%d+) (%d+)$")
    if pc then
        F.pose, F.bank_type = tonumber(pc), tonumber(pbt)
        if coop8_ghost_upper then coop8_ghost_upper(F.pose, F.bank_type) end
        return
    end
    local rn, rbank, rjm, rfx, rsnd = text:match("^wres (%S+) (%S+) (%S+) (%S+) (%S+)$")
    if rn then
        W.res = W.res or {}
        W.res[rn] = { bank = rbank ~= "-" and rbank or nil, jmap = rjm ~= "-" and rjm or nil, fx = rfx ~= "-" and rfx or nil,
            snd = rsnd ~= "-" and rsnd or nil }
        return
    end
    local wb, wbp = text:match("^wback (%S+) ?(%S*)$")
    if wb then BACK.path, BACK.parts = wb ~= "-" and wb or nil, wbp ~= "" and wbp or nil return end
    local pn, pcsv = text:match("^wparts (%S+) (%S+)$")
    if pn then
        W.parts = W.parts or {}
        W.parts[pn] = pcsv
        if F.info and F.info.name == pn and F.go then set_parts(F.go, pcsv) end
        return
    end
    if text == "wequip -" then F.sig, F.info = nil, nil park_gun() return end
    local name, path, joint, lx, ly, lz, qx, qy, qz, qw = text:match("^wequip (%S+) (%S+) (%S+) (%S+) (%S+) (%S+) (%S+) (%S+) (%S+) (%S+)$")
    if name then
        local sig = name .. " " .. path
        F.info = { name = name, path = path, joint = joint, lx = tonumber(lx), ly = tonumber(ly), lz = tonumber(lz),
            qx = tonumber(qx), qy = tonumber(qy), qz = tonumber(qz), qw = tonumber(qw) }
        if sig ~= F.sig or not F.go then F.sig = sig build_gun(F.info) end
    end
end
-- re-sync: our gun in hand (a friend who joins late sees it)
coop8_resync_providers = coop8_resync_providers or {}
coop8_resync_providers[#coop8_resync_providers + 1] = function()
    if coop8_weapons_gen ~= GEN then return nil end
    -- The poses are sent only when they change: a game that joined later never got them (2026-11-28: the owner's
    -- Ethan carried the baby, clip 9001 on layer 1 since before the bot's game started, and the bot's game showed
    -- the owner's body in the plain pose with the baby hanging at its hand). The re-sync sends the current ones.
    local out = { "wequip " .. (my.sig or "-"), "wback " .. (back_sent or "-") }
    if my.sig and my.parts_msg then out[#out + 1] = my.parts_msg end
    if pose_sent then out[#out + 1] = "wpose " .. pose_sent end
    if legs_sent then out[#out + 1] = "wlegs " .. legs_sent end
    if ext_sent then out[#out + 1] = "wext " .. ext_sent end
    if jack_sent then out[#out + 1] = "wjack " .. jack_sent end
    return out
end
if coop8_resync_personal then coop8_resync_personal[coop8_resync_providers[#coop8_resync_providers]] = true end

-- Our gun and pose are read only in play: while a load builds the player, asking it for the gun in hand throws inside
-- the game (third person: ~16 "get_equipWeaponObject" exception lines per load, bots 2026-11-30, t_load_quiet.py).
-- The friend's gun model (move_gun) keeps its own guards.
local function each_friend(f) if coop8_each_friend then coop8_each_friend(f) else f() end end
local function reading_ok()
    if coop8_in_play and not coop8_in_play() then return false end
    local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
    return not (stm and safe(stm.call, stm, "get_isRunningTransition") == true)
end
re.on_frame(function()
    if coop8_weapons_gen ~= GEN then return end
    local now = os.clock()
    local ok, err = true, nil
    if reading_ok() then
        ok, err = pcall(poll_equip, now)
        if not ok and (not coop8_err_new or coop8_err_new("weapons equip", err)) then log("equip error: " .. tostring(err)) end
        ok, err = pcall(poll_pose, now)
        if not ok and (not coop8_err_new or coop8_err_new("weapons pose", err)) then log("pose error: " .. tostring(err)) end
        ok, err = pcall(poll_back, now)
        if not ok and not W.back_err then W.back_err = true log("stowed gun error: " .. tostring(err)) end
    end
    each_friend(function()
        ok, err = pcall(move_gun)
        if not ok and (not coop8_err_new or coop8_err_new("weapons gun", err)) then log("gun error: " .. tostring(err)) end
        -- the friend's body built again (a pick of theirs, a load): their arm pose on the new one (review 2026-11-30)
        local root = coop8_ghost_body and coop8_ghost_body()
        if root ~= W.pose_root then
            W.pose_root = root
            if root and F.pose and coop8_ghost_upper then pcall(coop8_ghost_upper, F.pose, F.bank_type) end
        end
        ok, err = pcall(move_back, now)
        if not ok and not W.move_back_err then W.move_back_err = true log("back gun error: " .. tostring(err)) end
    end)
    ok, err = pcall(move_mine, now)
    if not ok and not W.mine_err then W.mine_err = true log("our own guns error: " .. tostring(err)) end
end)
-- The friend's models on their body are placed again just before the drawing, from this frame's joints: the body is
-- placed before LateUpdateBehavior (coop8_ghost's place_body), so models set at the end of the frame (above) were drawn
-- the next one, on the last frame's hand and back - a frame's step behind at a jog (review 2026-12-02;
-- t_ghost_smooth.py: 4 cm on the bots, up to 14). Only models already shown, made under the player we have now (a
-- load's new player: the old one's models are gone, and the end of the frame forgets them first), in play.
local function place_on_body()
    local root, shown = nil, false
    if coop8_ghost_body then root, shown = coop8_ghost_body() end
    if not root or not shown then return end
    local me = player()
    if not me or F.player_key == nil or safe(me.get_address, me) ~= F.player_key then return end
    if coop8_alive(F.go) and safe(F.go.call, F.go, "get_DrawSelf") == true then
        local pos, rot = friend_gun_pose()
        local tr = pos and safe(F.go.call, F.go, "get_Transform")
        if tr then pcall(tr.call, tr, "set_Position", pos) pcall(tr.call, tr, "set_Rotation", rot) end
    end
    if BACK.pk == F.player_key and coop8_alive(BACK.go) and safe(BACK.go.call, BACK.go, "get_DrawSelf") == true then
        local pos, rot = back_pose(root)
        local tr = pos and safe(BACK.go.call, BACK.go, "get_Transform")
        if tr then pcall(tr.call, tr, "set_Position", pos) pcall(tr.call, tr, "set_Rotation", rot) end
    end
end
re.on_pre_application_entry("PrepareRendering", (coop8_guard or function(_, f) return f end)("weapons place", function()
    if coop8_weapons_gen ~= GEN or not reading_ok() then return end
    each_friend(function()
        local ok, err = pcall(place_on_body)
        if not ok and not W.place_err then W.place_err = true log("the friend's models before the drawing: " .. tostring(err)) end
    end)
end))
destroy_all(OLD_F)                 -- the previous copy's models (a reload)
pcall(re.on_script_reset, function()
    if coop8_weapons_gen ~= GEN then return end
    pcall(function()
        for m in pairs(MINE.off) do pcall(m.call, m, "set_Enabled", true) end
        for _, go in pairs(MINE.cache) do pcall(go.call, go, "destroy", go) end
        for _, go in pairs(BACK.cache) do pcall(go.call, go, "destroy", go) end
        destroy_all(F)
    end)
end)
for _, go in pairs(OLD_BACK and OLD_BACK.cache or {}) do pcall(go.call, go, "destroy", go) end
if W.MINE_OLD then                 -- the previous copy's: the game's models on again, ours gone
    for m in pairs(W.MINE_OLD.off or {}) do pcall(m.call, m, "set_Enabled", true) end
    for _, go in pairs(W.MINE_OLD.cache or {}) do pcall(go.call, go, "destroy", go) end
    W.MINE_OLD = nil
end
log("loaded (generation " .. GEN .. ")")
