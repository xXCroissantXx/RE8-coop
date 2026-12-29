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
-- 2026-12-21 (owner: "make sure the player speed is matched no matter what view model they use"), real keys on the
-- bots: walking and sprinting are the same pace in both views, but third person starts and stops quicker (AccelSec
-- 0.20 / DeccelSec 0.10 against first person's 0.25 / 0.25: a walk stops in 0.15 s and 0.06 m against 0.24 s and
-- 0.18 m; with first person's two values third person measured the same as first), and its pace fully under water is
-- set higher (CompleteUnderWaterSpeedRate 0.5 against 0.35; not measured in water).
local ACC, DEC, WAT = "playerMovementConfig.AccelSec", "playerMovementConfig.DeccelSec", "water.<completeUnderWaterSpeedRate>k__BackingField"
c = coop8_pace_changes({ [AIM] = 0.5, [ACC] = 0.2, [DEC] = 0.1, [WAT] = 0.5 }, true)
if not (same(c[AIM], 0.9) and same(c[ACC], 0.25) and same(c[DEC], 0.25) and same(c[WAT], 0.35)) or count(c) ~= 4 then
    fails[#fails + 1] = string.format("third person's own four -> want first person's 0.9 / 0.25 / 0.25 / 0.35, got %s / %s / %s / %s (%d)",
        tostring(c[AIM]), tostring(c[ACC]), tostring(c[DEC]), tostring(c[WAT]), count(c))
end
c = coop8_pace_changes({ [AIM] = 0.9, [ACC] = 0.25, [DEC] = 0.25, [WAT] = 0.35 }, true)
if count(c) ~= 0 then fails[#fails + 1] = "already first person's four: want nothing, got " .. count(c) end
c = coop8_pace_changes({ [AIM] = 0.5, [ACC] = 0.2, [DEC] = 0.1, [WAT] = 0.5 }, false)
if count(c) ~= 0 then fails[#fails + 1] = "first person, four: want nothing, got " .. count(c) end
-- 2026-12-27: the stop from a sprint: a sprint's end clip goes on from where its steps are over, once, and no other clip
local SF = coop8_pace_stop_frame or function() return "missing" end
for _, k in ipairs({ { "ch01_1000_Knife_024_Sprint_R_End", 1.1, 94, 45 }, { "ch01_1000_Hands_024_Sprint_L_End", 0, 80, 38 }, { "ch01_1000_Knife_024_Sprint_R_End", 60, 94, nil },
    { "ch01_1000_Hands_Sprint_Loop", 1, 40, nil }, { "ch01_1000_Knife_001_Idle_Loop", 1, 290, nil }, { nil, 1, 290, nil }, { "ch01_1000_Knife_024_Sprint_R_End", 1, -1, nil } }) do
    local got = SF(k[1], k[2], k[3])
    if (got == nil) ~= (k[4] == nil) or got and (type(got) ~= "number" or math.abs(got - k[4]) > 1) then fails[#fails + 1] = "stop frame of " .. tostring(k[1]) .. " at " .. k[2] .. ": " .. tostring(got) .. ", want " .. tostring(k[4]) end
end
local INTER, RATE = "movement.<DashToDashEndInterFrame>k__BackingField", "movementParam.SprintEndFirstSpeedRate"
c = coop8_pace_changes({ [INTER] = 20, [RATE] = 0.3 }, true)
if not (same(c[INTER], 12) and same(c[RATE], 0)) then fails[#fails + 1] = "the sprint's stop: want blend 12, rate 0, got " .. tostring(c[INTER]) .. " / " .. tostring(c[RATE]) end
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
            return mc and safe(mc.get_field, mc, "playerMovementConfig"), tn, mc and safe(mc.get_field, mc, "playerMovementWaterConfig")
        end
    end
end
local pmc, conf_type, wmc = player_cfg()
local function water_rate()        -- the copy the game goes by (2026-12-28), on the movement's water object
    local go = sdk.get_managed_singleton("app.PropsManager"):get_field("<Player>k__BackingField")
    for _, comp in ipairs(go:call("get_Components"):get_elements()) do
        if comp:get_type_definition():get_full_name():find("^app%.PlayerUpdater") then
            local m = comp:call("get_playerMovement") local w = m and safe(m.get_field, m, "PlayerMovementWater")
            return w and safe(w.get_field, w, "<completeUnderWaterSpeedRate>k__BackingField")
        end
    end
end
local function others()        -- AccelSec, DeccelSec, the under-water rate, as they are now
    return safe(pmc.get_field, pmc, "AccelSec"), safe(pmc.get_field, pmc, "DeccelSec"), water_rate()
end
-- the two that make the sprint's stop (2026-12-27): on the player's movement object and its parameter; third person only
local function stop_values()
    local go = sdk.get_managed_singleton("app.PropsManager"):get_field("<Player>k__BackingField")
    for _, comp in ipairs(go:call("get_Components"):get_elements()) do
        if comp:get_type_definition():get_full_name():find("^app%.PlayerUpdater") then
            local m = comp:call("get_playerMovement")
            local pa = m and safe(m.call, m, "get_playerMovementParam")
            return m and safe(m.get_field, m, "<DashToDashEndInterFrame>k__BackingField"), pa and safe(pa.get_field, pa, "SprintEndFirstSpeedRate")
        end
    end
end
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
        local a, d, w = others()
        if not (same(v, 0.9) and same(a, 0.25) and same(d, 0.25) and same(w, 0.35)) then
            if now > 3 then
                ME.result = string.format("FAIL third person after 3 s: aim rate %s (want 0.9), AccelSec %s (0.25), DeccelSec %s (0.25), under water %s (0.35)",
                    tostring(v), tostring(a), tostring(d), tostring(w))
            end
            return
        end
        ME.applied_at = now
        local i0, r0 = stop_values()
        coop8_pace_restore()
        local i1, r1 = stop_values()
        ME.stop = string.format("the sprint's stop %s / %s, put back %s / %s", tostring(i0), tostring(r0), tostring(i1), tostring(r1))
        ME.stop_ok = same(i0, 12) and same(r0, 0) and same(i1, 20) and same(r1, 0.3)
        ME.restored = safe(pmc.get_field, pmc, "AimSpeedRate")
        ME.restored_others = { others() }
        ME.phase, ME.t1 = "again", now
    elseif ME.phase == "again" then
        if not same(v, 0.9) then
            if now - ME.t1 > 3 then ME.result = "FAIL third person: not set again after the restore (aim rate " .. tostring(v) .. ")" end
            return
        end
        local orig = coop8_pace.orig and coop8_pace.orig[AIM]
        local a, d, w = others()
        local ro = ME.restored_others or {}
        local ok = same(ME.restored, orig) and not same(orig, 0.9)
            and same(ro[1], 0.2) and same(ro[2], 0.1) and same(ro[3], 0.5) and same(a, 0.25) and same(d, 0.25) and same(w, 0.35)
        local i2, r2 = stop_values()
        ok = ok and ME.stop_ok and same(i2, 12) and same(r2, 0)
        ME.result = (ok and "PASS " or "FAIL ") .. string.format("third person: aim rate 0.9 within %.1f s; restore put back %s (the game's %s) and "
            .. "AccelSec / DeccelSec / under water %s / %s / %s (the game's 0.2 / 0.1 / 0.5); set again within %.1f s: %s / %s / %s (first person's 0.25 / 0.25 / 0.35); " .. ME.stop .. " (12 / 0, 20 / 0.3)",
            ME.applied_at, tostring(ME.restored), tostring(orig), tostring(ro[1]), tostring(ro[2]), tostring(ro[3]), now - ME.t1, tostring(a), tostring(d), tostring(w))
    end
end)
return "running (" .. (ME.tps and "third" or "first") .. " person)"
