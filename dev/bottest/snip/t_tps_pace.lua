-- t_tps_pace.lua (dev test, ~4 s, any game): third person moves at first person's pace (owner 2026-12-01: "the third
-- person walking speed should be matched to first person"). Measured with real keys in bot B (2026-12-01): forward,
-- sideways and backward walking are the game's same 2.6 / 2.6 / 1.3 m/s in both modes, but walking while aiming is
-- 2.22 m/s in first person and 1.29 in third: the player's movement settings say AimSpeedRate 0.9 and 0.5.
-- Pure part: coop8_pace_changes picks what to write. Live part, third-person game: the player's settings carry first
-- person's value (the module's own tick), coop8_pace_restore puts the game's own back, and the tick sets ours again.
-- First-person game: nothing is written.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
if not (coop8_pace_changes and coop8_pace_restore and coop8_pace) then return "FAIL: no coop8_pace" end
local AIM = "playerMovementConfig.AimSpeedRate"
local fails = {}
local function same(a, b) return a ~= nil and b ~= nil and math.abs(a - b) < 0.001 end
local function count(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end
-- pure cases
local c = coop8_pace_changes({ [AIM] = 0.5 }, true)
if not same(c[AIM], 0.9) or count(c) ~= 1 then fails[#fails + 1] = "third person 0.5 -> want { aim 0.9 }, got " .. tostring(c[AIM]) .. " (" .. count(c) .. ")" end
c = coop8_pace_changes({ [AIM] = 0.9 }, true)
if count(c) ~= 0 then fails[#fails + 1] = "already 0.9: want nothing, got " .. count(c) end
c = coop8_pace_changes({ [AIM] = 0.5 }, false)
if count(c) ~= 0 then fails[#fails + 1] = "first person: want nothing, got " .. count(c) end
c = coop8_pace_changes({}, true)
if count(c) ~= 0 then fails[#fails + 1] = "unreadable: want nothing, got " .. count(c) end
if #fails > 0 then return "FAIL " .. table.concat(fails, "; ") end

-- live part
local function tps_mode() local m = sdk.find_type_definition("app.UtilApp"):get_method("isTPSGameMode") local ok, v = pcall(m.call, m, nil) return ok and v == true end
-- the player's movement settings and its configure component's type (the script changes only Ethan's third person)
local function player_cfg()
    local pm = sdk.get_managed_singleton("app.PropsManager")
    local go = pm and safe(pm.get_field, pm, "<Player>k__BackingField")
    local comps = go and safe(go.call, go, "get_Components")
    for _, comp in ipairs(comps and safe(comps.get_elements, comps) or {}) do
        local tn = comp:get_type_definition():get_full_name()
        if tn:find("^app%.PlayerConfigure") then
            local cfg = safe(comp.get_field, comp, "configuration")
            local mc = cfg and safe(cfg.get_field, cfg, "movementConfiguration")
            return mc and safe(mc.get_field, mc, "playerMovementConfig"), tn
        end
    end
end
local pmc, conf_type = player_cfg()
if not pmc then return "SKIP: no player (pure part passed)" end
local tps = tps_mode()
if tps and conf_type ~= "app.PlayerConfigurePl1001" then return "SKIP: third person as " .. tostring(conf_type) .. " (not measured, left alone; pure part passed)" end
local ME = { t0 = os.clock(), phase = "applied", tps = tps, writes0 = coop8_pace.writes or 0, ticks0 = coop8_pace.ticks or 0,
    fp_value = pmc:get_field("AimSpeedRate") }
TTP = ME
re.on_frame(function()
    if TTP ~= ME or ME.result then return end
    local now = os.clock() - ME.t0
    local v = safe(pmc.get_field, pmc, "AimSpeedRate")
    if not ME.tps then
        if now < 2.5 then return end
        local ticks = (coop8_pace.ticks or 0) - ME.ticks0
        local ok = (coop8_pace.writes or 0) == ME.writes0 and same(v, ME.fp_value) and ticks >= 1
        ME.result = (ok and "PASS " or "FAIL ") .. string.format("first person: aim rate %s (was %s), writes %d -> %d (want none) in %d looks of the script (want 1+)",
            tostring(v), tostring(ME.fp_value), ME.writes0, coop8_pace.writes or 0, ticks)
        return
    end
    if ME.phase == "applied" then
        if not same(v, 0.9) then
            if now > 3 then ME.result = "FAIL third person: aim rate " .. tostring(v) .. " after 3 s (want 0.9)" end
            return
        end
        ME.applied_at = now
        coop8_pace_restore()
        ME.restored = safe(pmc.get_field, pmc, "AimSpeedRate")
        ME.phase, ME.t1 = "again", now
    elseif ME.phase == "again" then
        if not same(v, 0.9) then
            if now - ME.t1 > 3 then ME.result = "FAIL third person: not set again after the restore (aim rate " .. tostring(v) .. ")" end
            return
        end
        local orig = coop8_pace.orig and coop8_pace.orig[AIM]
        local ok = same(ME.restored, orig) and not same(orig, 0.9)
        ME.result = (ok and "PASS " or "FAIL ") .. string.format("third person: aim rate 0.9 within %.1f s; restore put back %s (the game's %s); set again within %.1f s",
            ME.applied_at, tostring(ME.restored), tostring(orig), now - ME.t1)
    end
end)
return "running (" .. (ME.tps and "third" or "first") .. " person)"
