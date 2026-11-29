-- bot_fight.lua (bot harness, dev only): the bot fights. Needs bot_prelude.lua and bot_walk.lua loaded first.
-- Each frame: the nearest awake enemy the mod tracks (coop8_enemies.tracked; lycans and the like, not animals em30xx
-- or people em4xxx) within FIGHT_RANGE m is the target. Then the bot stops walking, turns its camera onto the
-- target's chest (PlayerCameraTPS.set_cameraRotation, +Z forward, yaw then pitch) and holds Aim; once aimed for
-- AIM_SETTLE s it presses Fire every FIRE_EVERY s, Reload when the gun is empty. With no gun in hand it uses the
-- knife (Attack) when the enemy is within KNIFE_RANGE m and walks up to it otherwise.
-- Input is answered on the bot's own InputUpdater.isRequested (ids from inputNameToId, 2026-11-27):
--   Aim 4026379599, Fire 3529767391, Reload 2492591405, Attack 1092595404
-- BOT_FIGHT.on = false switches it off. BOT_FIGHT.test = {x,y,z}: aim and shoot at a point (test).
_G.BOT_FIGHT = _G.BOT_FIGHT or {}
local F = _G.BOT_FIGHT
F.on = true
F.shots = F.shots or 0
F.state = "idle"
F.req = F.req or {}
local FIGHT_RANGE, KNIFE_RANGE, AIM_SETTLE, FIRE_EVERY, PRESS_S = 14.0, 1.8, 0.35, 0.6, 0.08
local ID = { aim = 4026379599, fire = 3529767391, reload = 2492591405, attack = 1092595404 }

if not _G.BOT_FIGHT_HOOKED then
    _G.BOT_FIGHT_HOOKED = true
    local td = sdk.find_type_definition("app.Input.InputUpdater")
    local ans = nil
    sdk.hook(td:get_method("isRequested"), function(args)
        ans = nil
        local F = _G.BOT_FIGHT
        if not F.on then return end
        local id = sdk.to_int64(args[3]) & 0xFFFFFFFF
        for k, v in pairs(ID) do if v == id and F.req[k] ~= nil then ans = F.req[k] break end end
    end, function(r)
        if ans ~= nil then local a = ans ans = nil return sdk.to_ptr(a and 1 or 0) end
        return r
    end)
    -- Aim and fire aren't asked through InputUpdater.isRequested with a gun in hand (no Aim / Fire id is asked at
    -- all; eight unknown ids pressed one by one did nothing, 2026-11-27): the gun asks itself, through
    -- PlayerGun.isSatisfyAimCommand() and isInputAttack(Bool) / isInputAttackDown(). Those are answered for the bot.
end
-- (2026-11-29) first person: the player's gun / melee components are the base app.PlayerGun / app.PlayerMelee (third
-- person: app.PlayerGunPl1001 / app.PlayerMeleePl1001); the bot answers the questions on both.
if not _G.BOT_FIGHT_HOOKED2 then
    _G.BOT_FIGHT_HOOKED2 = true
    for _, gtn in ipairs({ "app.PlayerGunPl1001", "app.PlayerGun" }) do
        local gt0 = sdk.find_type_definition(gtn)
        for _, pair in ipairs({ { "isSatisfyAimCommand", "aim" }, { "isInputAttack", "fire" }, { "isInputAttackDown", "fire" } }) do
            local m = gt0 and gt0:get_method(pair[1])
            if m then
                local want = nil
                sdk.hook(m, function(args)
                    local F = _G.BOT_FIGHT
                    want = F.on and F.req[pair[2]] or nil
                end, function(r)
                    if want ~= nil then local a = want want = nil return sdk.to_ptr(a and 1 or 0) end
                    return r
                end)
            end
        end
    end
    for _, mtn in ipairs({ "app.PlayerMeleePl1001", "app.PlayerMelee" }) do
        local mt = sdk.find_type_definition(mtn)
        for _, nm in ipairs({ "isInputAttack", "isInputAttackDown" }) do
            local m = mt and mt:get_method(nm)
            if m then
                local want = nil
                sdk.hook(m, function(args) local F = _G.BOT_FIGHT want = F.on and F.req.attack or nil end,
                    function(r) if want ~= nil then local a = want want = nil return sdk.to_ptr(a and 1 or 0) end return r end)
            end
        end
    end
    -- shots counted (also tells whether firing works)
    local gt = sdk.find_type_definition("app.PlayerGunPl1001")
    local sm = gt and gt:get_method("shoot")
    if sm then sdk.hook(sm, function(args) _G.BOT_FIGHT.shots = (_G.BOT_FIGHT.shots or 0) + 1 end, function(r) return r end) end
end

local function updater(go)
    for _, c in ipairs(go:call("get_Components"):get_elements()) do
        if c:get_type_definition():get_full_name():find("^app.PlayerUpdater") then return c end
    end
end
local function chest(e)
    local p = e.go:call("get_Transform"):call("get_Position")
    return p.x, p.y + 1.3, p.z
end
local function pick_target(me)
    local best, bd = nil, FIGHT_RANGE
    for id, e in pairs(coop8_enemies and coop8_enemies.tracked or {}) do
        local name = id:match("/(em%d%d%d%d)") or id:match("(em%d%d%d%d)") or ""
        local fighter = not name:match("^em30") and not name:match("^em4")
        if fighter and not e.dead and (e.hp or 1) > 0 then
            local ok, alive = pcall(function()
                return e.go:call("get_DrawSelf") and e.go:call("get_UpdateSelf") and not e.dc:call("get_isDead")
            end)
            if ok and alive then
                local x, y, z = chest(e)
                local d = math.sqrt((x - me.x) ^ 2 + (z - me.z) ^ 2)
                if d < bd and math.abs(y - me.y) < 4 then best, bd = e, d end
            end
        end
    end
    return best, bd
end

local aim_t, fire_t, press_until = nil, 0, 0
_G.BOT_FIGHT_TICK = function()
    local F = _G.BOT_FIGHT
    F.req = {}
    if not F.on then F.state = "off" return end
    local now = os.clock()
    if coop8_event_running and coop8_event_running(now) then F.state = "scene" aim_t = nil return end
    local go = B.player()
    if not go then F.state = "no player" return end
    local me = go:call("get_Transform"):call("get_Position")
    local tx, ty, tz, d
    if F.test then tx, ty, tz = F.test[1], F.test[2], F.test[3] d = math.sqrt((tx - me.x) ^ 2 + (tz - me.z) ^ 2)
    else
        local e
        e, d = pick_target(me)
        if not e then F.state = "no enemy" aim_t = nil return end
        tx, ty, tz = chest(e)
        F.target = e.id
    end
    local u = updater(go)
    local g = u:call("get_playerGun")
    local held = g:call("get_equipWeaponObject")
    local has_gun = held ~= nil and held:get_type_definition():get_name() == "WeaponGunCore"
    -- housekeeping every 5 s: gun back in hand if it was put away (cutscenes, interactions), and spare handgun
    -- ammo kept above 20 (the bot is a test helper; this is its own game's inventory only)
    if now - (F.house_t or 0) > 5 then
        F.house_t = now
        pcall(function()
            local im = sdk.get_managed_singleton("app.InventoryManager")
            local inv = im:call("get_activeInventory")
            if (inv:call("getTotalStackSize", 1179972000, false, false) or 0) < 20 then im:call("createAndAddItem", 1179972000, 40, 0, 0) end
            if held == nil then          -- hands empty (a knife in hand stays)
                local items = inv:call("get_items")
                for i = 0, items:call("get_Count") - 1 do
                    local it = items:call("get_Item", i)
                    if it:get_type_definition():get_name() == "WeaponGunCore" then
                        u:call("get_playerWeaponChange"):call("requestUseItem", it, false, false)
                        break
                    end
                end
            end
        end)
    end
    -- turn the camera onto the target
    local dx, dy, dz = tx - me.x, ty - (me.y + 1.5), tz - me.z
    local th = math.atan(dx, dz)
    local ph = -math.atan(dy, math.max(0.1, math.sqrt(dx * dx + dz * dz)))
    local qy = Quaternion.new(math.cos(th / 2), 0, math.sin(th / 2), 0)
    local qx = Quaternion.new(math.cos(ph / 2), math.sin(ph / 2), 0, 0)
    u:call("get_playerCamera"):call("set_cameraRotation", qy * qx)
    if has_gun then
        _G.BOT_WALK.on = false                 -- stand and shoot
        F.req.aim = true
        aim_t = aim_t or now
        -- empty magazine: the reload key isn't read either (the bot stood on "0 / 70" with the Reload prompt up),
        -- so the gun's own tryReload() is called; also when firing has produced no shot for 1.5 s
        if F.shots ~= F.last_shots then F.last_shots, F.shot_t = F.shots, now end
        local stalled = now - aim_t > 1.5 and now - (F.shot_t or 0) > 1.5
        if g:call("get_isGunShootEmpty") == true or stalled then
            if now - (F.reload_t or 0) > 2.5 then
                F.reload_t = now
                local ok, r = pcall(g.call, g, "tryReload")
                F.reloads = (F.reloads or 0) + 1
                F.shot_t = now + 2.5          -- give the reload time before calling it stalled again
            end
            F.state = "reload"
        elseif now - aim_t > AIM_SETTLE then
            if now - fire_t > FIRE_EVERY then fire_t = now press_until = now + PRESS_S end
            F.req.fire = now < press_until
            F.state = string.format("shoot (%.1f m)", d)
        else F.state = "aim" end
    else
        aim_t = nil
        if d <= KNIFE_RANGE then
            _G.BOT_WALK.on = false
            if now - fire_t > FIRE_EVERY then fire_t = now press_until = now + PRESS_S end
            F.req.attack = now < press_until
            F.state = "knife"
        else F.state = "closing in" end      -- the walker brings it closer (it follows the friend; close enough)
    end
end
if not _G.BOT_FIGHT_FRAME then
    _G.BOT_FIGHT_FRAME = true
    re.on_frame(function() if _G.BOT_FIGHT_TICK then pcall(_G.BOT_FIGHT_TICK) end end)
end
return "bot fights"
