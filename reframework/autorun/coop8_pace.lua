-- coop8_pace.lua: village-coop, third person moves at first person's pace.
-- Owner 2026-11-30 (playtest): "the first person mode seems to walk faster than the third person mode"; 2026-12-01:
-- "the third person walking speed should be matched to first person".
-- Measured with real keys in a test copy (2026-12-01, the village farm, Ethan, keys held down; m/s, the median after
-- the first half second; third person "game" is without this script):
--                         first person   third person (game)   third person (this script)
--     forward                 2.58           2.61
--     sideways                2.52           2.59
--     backward                1.29           1.30 (*)
--     aiming, forward         2.16-2.22      1.29                  2.29-2.32
--     aiming, backward        1.09                                 1.17
--     aiming, sideways        2.33                                 2.29
--   (*) a first run read 1.17: a slow start, not the pace.
-- The game's movement settings (the player's configure component -> configuration.movementConfiguration, an
-- app.PlayerMovementConfiguration; its playerMovementConfig) are the same in both modes - WalkSpeed 2.625,
-- SprintSpeed 4.125, BackSpeedRate 0.5, GuardSpeedRate 0.9, CatchSpeedRate 0.5, DyingWalkSpeed 1.3125, crouching
-- 1.8 - except AimSpeedRate: 0.9 in first person (app.PlayerConfigureFPS), 0.5 in third (app.PlayerConfigurePl1001).
-- So in a third-person game (UtilApp.isTPSGameMode) our player's AimSpeedRate is set to first person's 0.9. The
-- planted foot doesn't slide at that pace (0.003 m/s). AccelSec, DeccelSec and AngleFollowSec differ too (how quickly
-- third person's body starts, stops and turns): that is feel, not pace, and stays the game's.
-- It applies whenever we play in third person, with or without a friend (owner: third person matched to first).
-- Only Ethan's third-person settings were measured: another third-person character is left as the game has it.
-- The game rebuilds the settings on every load (back to 0.5, set again within a second), so nothing outlives a load
-- or reaches a first-person game; the game's value is also put back when the scripts are reset.

local GEN = (coop8_pace_gen or 0) + 1
coop8_pace_gen = GEN
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local ref_log = log
local function log(msg) if ref_log then pcall(ref_log.info, "[coop8_pace] " .. tostring(msg)) end end

-- First person's values (app.PlayerConfigureFPS, read in game 2026-12-01), by "<sub-configuration>.<field>".
local FIRST_PERSON = {
    ["playerMovementConfig.AimSpeedRate"] = 0.9,
}
local MEASURED = "app.PlayerConfigurePl1001"      -- Ethan in third person: the one whose settings were measured
local CHECK_EVERY = 1.0                            -- s

coop8_pace = coop8_pace or {}
local P = coop8_pace
P.orig = P.orig or {}           -- path -> the game's own third-person value, as first seen
P.writes = P.writes or 0
P.ticks = P.ticks or 0          -- looks taken (the test checks the script ran in a first-person game too)
P.other_seen = P.other_seen or {}

-- What to write: path -> first person's value, for each value that could be read and differs. Third person only.
function coop8_pace_changes(current, tps)
    local out = {}
    if not tps then return out end
    for path, want in pairs(FIRST_PERSON) do
        local v = current[path]
        if type(v) == "number" and math.abs(v - want) > 0.001 then out[path] = want end
    end
    return out
end

local function tps_mode()
    local td = sdk.find_type_definition("app.UtilApp")
    local m = td and td:get_method("isTPSGameMode")
    return m ~= nil and safe(m.call, m, nil) == true
end
-- Our player's movement configuration, when the player is the one measured (nil otherwise).
local function movement_config()
    local pm = sdk.get_managed_singleton("app.PropsManager")
    local go = pm and safe(pm.get_field, pm, "<Player>k__BackingField")
    local comps = go and safe(go.call, go, "get_Components")
    for _, c in ipairs(comps and safe(comps.get_elements, comps) or {}) do
        local tn = safe(function() return c:get_type_definition():get_full_name() end) or ""
        if tn:find("^app%.PlayerConfigure") then
            if tn == "app.PlayerConfigureFPS" then return nil end     -- (a first-person moment)
            if tn ~= MEASURED then
                if not P.other_seen[tn] then P.other_seen[tn] = true log("third person as " .. tn .. ": its pace stays the game's (not measured)") end
                return nil
            end
            local cfg = safe(c.get_field, c, "configuration")
            return cfg and safe(cfg.get_field, cfg, "movementConfiguration")
        end
    end
end
local function split(path) return path:match("^([^.]+)%.(.+)$") end
local function read_all(mc)
    local cur, objs = {}, {}
    for path in pairs(FIRST_PERSON) do
        local sub, field = split(path)
        local o = safe(mc.get_field, mc, sub)
        local v = o and safe(o.get_field, o, field)
        if type(v) == "number" then cur[path], objs[path] = v, o end
    end
    return cur, objs
end

local function apply()
    P.ticks = P.ticks + 1
    if not tps_mode() then return end
    local mc = movement_config()
    if not mc then return end
    local cur, objs = read_all(mc)
    for path, want in pairs(coop8_pace_changes(cur, true)) do
        local _, field = split(path)
        if P.orig[path] == nil then P.orig[path] = cur[path] end
        if pcall(objs[path].set_field, objs[path], field, want) then
            P.writes = P.writes + 1
            log(string.format("third person: %s %.3f -> %.3f (first person's)", path, cur[path], want))
        end
    end
end

-- Put the game's own values back (the scripts' reset, the test). Returns how many were put back.
function coop8_pace_restore()
    if not tps_mode() then return 0 end
    local mc = movement_config()
    if not mc then return 0 end
    local _, objs = read_all(mc)
    local n = 0
    for path, orig in pairs(P.orig) do
        local _, field = split(path)
        if objs[path] and pcall(objs[path].set_field, objs[path], field, orig) then n = n + 1 end
    end
    if n > 0 then log("the game's own pace put back (" .. n .. ")") end
    return n
end

local next_t = 0
re.on_frame(function()
    if coop8_pace_gen ~= GEN then return end
    local now = os.clock()
    if now < next_t then return end
    next_t = now + CHECK_EVERY
    pcall(apply)
end)
pcall(re.on_script_reset, function()
    if coop8_pace_gen ~= GEN then return end
    pcall(coop8_pace_restore)
end)
log("loaded (generation " .. GEN .. ")")
