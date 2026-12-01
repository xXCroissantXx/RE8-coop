-- bot_prelude.lua (bot harness, dev only): the bots' toolkit inside each Village copy. Modelled on Molded
-- Together's RE7 local/bottest/bot_prelude.lua; only what has been checked in RE8 1.2.3.9 is here.
--   B.state()            player name, position, folder, third-person?, transition running?
--   B.find_all(type)     every component of a type in the scene
--   B.census()           counts of app.* behaviour types by family + the objects carrying them (read-only)
--   B.near(family, r)    objects of a family within r metres: name, type, position, distance (read-only)
_G.B = _G.B or {}
local B = _G.B
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local function scene()
    return sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
end
local function elems(arr) return arr and (safe(arr.get_elements, arr) or {}) or {} end
function B.find_all(tn)
    local t = safe(sdk.typeof, tn)
    if not t then return {} end
    return elems(safe(function() return scene():call("findComponents(System.Type)", t) end))
end
function B.player()
    local p = sdk.get_managed_singleton("app.PropsManager")
    return p and p:get_field("<Player>k__BackingField")
end
local function pos_of(go) return safe(function() return go:call("get_Transform"):call("get_Position") end) end
function B.state()
    local go = B.player()
    if not go then return "no player" end
    local v, f = pos_of(go), safe(go.call, go, "get_Folder")
    local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
    local U = sdk.find_type_definition("app.UtilApp")
    return string.format("%s %.2f %.2f %.2f folder=%s tps=%s transition=%s", go:call("get_Name"), v.x, v.y, v.z,
        tostring(f and safe(f.call, f, "get_Path")), tostring(safe(function() return U:get_method("isTPSGameMode"):call(nil) end)),
        tostring(stm and safe(stm.call, stm, "get_isRunningTransition")))
end

-- Families: type-name patterns for the systems co-op has to share (names from the generated assembly, 2026-11-26).
B.FAMILIES = {
    interact = { "^app%.Interact" },
    door = { "Door" },
    item = { "^app%.ItemGet", "^app%.SetItem", "^app%.ItemSpawn", "^app%.ItemCore", "ItemBreakBox" },
    enemy = { "^app%.Enemy", "^app%.Em%d" },
    props = { "^app%.Props" },
    event = { "^app%.GameEvent", "^app%.EventAction", "Timeline" },
    objective = { "Objective" },
}
local function family_of(tn)
    for fam, pats in pairs(B.FAMILIES) do
        for _, p in ipairs(pats) do if tn:find(p) then return fam end end
    end
end
local function behaviours()
    return B.find_all("via.Behavior")
end
function B.census()
    local counts, total = {}, 0
    for _, c in ipairs(behaviours()) do
        local tn = safe(function() return c:get_type_definition():get_full_name() end) or "?"
        local fam = family_of(tn)
        if fam then
            counts[fam] = counts[fam] or {}
            counts[fam][tn] = (counts[fam][tn] or 0) + 1
            total = total + 1
        end
    end
    local out = { "behaviours in families: " .. total }
    for fam, t in pairs(counts) do
        local rows = {}
        for tn, n in pairs(t) do rows[#rows + 1] = { tn, n } end
        table.sort(rows, function(a, b) return a[2] > b[2] end)
        local s = {}
        for i = 1, math.min(#rows, 25) do s[#s + 1] = rows[i][1]:gsub("^app%.", "") .. " x" .. rows[i][2] end
        out[#out + 1] = string.format("[%s] %d types: %s", fam, #rows, table.concat(s, ", "))
    end
    return table.concat(out, "\n")
end
function B.near(fam, radius)
    local me = B.player() and pos_of(B.player())
    if not me then return "no player" end
    local seen, rows = {}, {}
    for _, c in ipairs(behaviours()) do
        local tn = safe(function() return c:get_type_definition():get_full_name() end) or "?"
        if family_of(tn) == fam then
            local go = safe(c.call, c, "get_GameObject")
            local p = go and pos_of(go)
            if p then
                local d = math.sqrt((p.x - me.x) ^ 2 + (p.y - me.y) ^ 2 + (p.z - me.z) ^ 2)
                local key = tostring(safe(go.call, go, "get_Name")) .. "|" .. tn
                if d <= (radius or 15) and not seen[key .. string.format("%.1f%.1f", p.x, p.z)] then
                    seen[key .. string.format("%.1f%.1f", p.x, p.z)] = true
                    rows[#rows + 1] = { d, string.format("%5.1f m  %-40s %s  (%.2f %.2f %.2f) draw=%s", d, tostring(safe(go.call, go, "get_Name")),
                        tn:gsub("^app%.", ""), p.x, p.y, p.z, tostring(safe(go.call, go, "get_DrawSelf"))) }
                end
            end
        end
    end
    table.sort(rows, function(a, b) return a[1] < b[1] end)
    local out = {}
    for i = 1, math.min(#rows, 60) do out[#out + 1] = rows[i][2] end
    return #rows .. " " .. fam .. " objects within " .. (radius or 15) .. " m\n" .. table.concat(out, "\n")
end
-- Player health (app.DamageController, via PlayerUpdater.get_playerstatus():get_damageController()), warp
-- (app.MoveController.warp(vec3, Quaternion)) and a bot "god mode" that tops health up every frame.
function B.damage_controller()
    local go = B.player()
    if not go then return nil end
    for _, c in ipairs(elems(safe(go.call, go, "get_Components"))) do
        local st = safe(c.call, c, "get_playerstatus")
        if st then return safe(st.call, st, "get_damageController") end
    end
end
function B.health()
    local dc = B.damage_controller()
    return dc and (tostring(safe(dc.call, dc, "get_health")) .. "/" .. tostring(safe(dc.call, dc, "get_maxHealth")) .. " dead=" .. tostring(safe(dc.call, dc, "get_isDead"))) or "no damage controller"
end
function B.warp(x, y, z)
    local go = B.player()
    local mc = go:call("getComponent(System.Type)", sdk.typeof("app.MoveController"))
    mc:call("warp(via.vec3, via.Quaternion)", Vector3f.new(x, y, z), go:call("get_Transform"):call("get_Rotation"))
    return B.state()
end
function B.god_on()
    _G.BOT_GOD_ON = true
    _G.coop8_revive_off = true     -- the mod's downed state would hold a bot in place
    if _G.BOT_GOD_HOOKED then return "on" end
    _G.BOT_GOD_HOOKED = true
    _G.BOT_GOD_TOPUPS = 0
    _G.BOT_GOD_SAVES = 0
    -- Topping health up doesn't stop an instant kill (the roller trap at c02_1_Main 1500 killed both bots,
    -- 2026-11-27 07:45). The game asks app.DamageController.canDie(DamageInfo) first: for our player's controller
    -- the answer is made "no" while god mode is on.
    local cd = sdk.find_type_definition("app.DamageController"):get_method("canDie")
    if cd then
        local mine = false
        sdk.hook(cd, function(args)
            mine = false
            if not _G.BOT_GOD_ON then return end
            local ok, same = pcall(function()
                local dc = B.damage_controller()
                return dc ~= nil and sdk.to_managed_object(args[2]):get_address() == dc:get_address()
            end)
            mine = ok and same
        end, function(ret)
            if mine then mine = false _G.BOT_GOD_SAVES = _G.BOT_GOD_SAVES + 1 return sdk.to_ptr(0) end
            return ret
        end)
    end
    -- The roller trap doesn't ask canDie either: bot B got the game over screen on 900/1000 health, not dead
    -- (2026-11-27 10:05). It is a scripted game over: app.GameOverManager.requestGameOver() (no arguments, returns
    -- nothing) and app.PlayerStatus.set_isGameOver. Both are refused while god mode is on.
    _G.BOT_GOD_GAMEOVERS = 0
    for _, hk in ipairs({ { "app.GameOverManager", "requestGameOver" }, { "app.PlayerStatus", "set_isGameOver" } }) do
        local td = sdk.find_type_definition(hk[1])
        local m = td and td:get_method(hk[2])
        if m then sdk.hook(m, function(args)
            if not _G.BOT_GOD_ON then return end
            if hk[2] == "set_isGameOver" and (sdk.to_int64(args[3]) & 1) == 0 then return end
            _G.BOT_GOD_GAMEOVERS = _G.BOT_GOD_GAMEOVERS + 1
            return sdk.PreHookResult.SKIP_ORIGINAL
        end, function(r) return r end) end
    end
    re.on_frame(function()
        if not _G.BOT_GOD_ON then return end
        pcall(function()
            for _, c in ipairs(elems(safe(B.player().call, B.player(), "get_Components"))) do
                local st = safe(c.call, c, "get_playerstatus")
                if st then if st:call("get_isGameOver") == true then st:call("set_isGameOver", false) end break end
            end
            local dc = B.damage_controller()
            local mx = dc and dc:call("get_maxHealth")
            if dc and mx and mx > 0 and (dc:call("get_health") or 0) < mx * 0.9 then
                dc:call("setHealth(System.Single, System.Single)", mx, mx)
                _G.BOT_GOD_TOPUPS = _G.BOT_GOD_TOPUPS + 1
            end
        end)
    end)
    return "on"
end
function B.god_off() _G.BOT_GOD_ON = false _G.coop8_revive_off = false return "off" end
-- Enemies the mod tracks (coop8_enemies.lua): id, health, dead, position. B.hurt(id, amount) damages one here.
function B.enemies()
    local rows = {}
    for id, e in pairs(coop8_enemies and coop8_enemies.tracked or {}) do
        local p = pos_of(e.go)
        rows[#rows + 1] = string.format("%s hp=%s/%s dead=%s %s", id, tostring(safe(e.dc.call, e.dc, "get_health")), tostring(safe(e.dc.call, e.dc, "get_maxHealth")),
            tostring(safe(e.dc.call, e.dc, "get_isDead")), p and string.format("(%.1f %.1f %.1f)", p.x, p.y, p.z) or "")
    end
    table.sort(rows)
    return #rows .. " tracked\n" .. table.concat(rows, "\n")
end
function B.hurt(id, amount)
    local e = coop8_enemies.tracked[id]
    if not e then return "not tracked: " .. tostring(id) end
    -- (an attack of our player's, as a shot would tell coop8_enemies - see coop8_enemies_our_attack)
    if coop8_enemies_our_attack then coop8_enemies_our_attack(os.clock()) end
    e.dc:call("addManualDamage(via.GameObject, System.Single)", B.player(), amount + 0.0)
    return "hp now " .. tostring(e.dc:call("get_health")) .. " dead=" .. tostring(e.dc:call("get_isDead"))
end
-- Game over screen: B.game_over() says whether it is up; B.retry() presses its Restart (the game's own onRestart).
function B.game_over() return #B.find_all("app.GUIGameOver") > 0 end
function B.retry()
    local g = B.find_all("app.GUIGameOver")[1]
    if not g then return "no game over screen" end
    g:call("onRestart")
    return "restart asked"
end
return "prelude ready"
