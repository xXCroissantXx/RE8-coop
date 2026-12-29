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
-- planted foot doesn't slide at that pace (0.003 m/s).
-- 2026-12-21 (owner: "make sure the player speed is matched no matter what view model they use"), real keys held 3 s on
-- the bots' straight lane, first person / third person as the game has it / third person with this script's values:
--     walk: top m/s            2.61          2.62-2.63          2.62
--           s to 95% of it     0.27          0.23-0.27          0.29
--           m in 1st second    2.25          2.25-2.28          2.19
--           stop, s / m        0.24 / 0.18   0.15 / 0.06        0.24 / 0.17
--     sprint: top m/s          4.10-4.13     4.08-4.11          4.11
--           stop, s / m        0.26 / 0.28   1.36 / 0.71        1.38 / 0.76
--           m in all           12.2          13.5               13.4
-- So the pace is the same; third person starts and stops a walk quicker by its AccelSec 0.20 / DeccelSec 0.10 (first
-- person: 0.25 / 0.25), and with first person's two values it measures as first person does. They are set too.
-- The stop from a sprint (owner 2026-12-27: "Fix both"; "because of the third person animation"): third person plays an
-- end clip (ch01_1000_*_024_Sprint_L_End / _R_End, 80 / 94 frames) that carries the body on, on the bots' lane 1.1 m
-- with the left foot in front and 1.75 m with the right, against 0.46 m in 0.3 s in first person. Three parts, measured
-- apart: the clip's own steps (1.1 m of the right one), the sprint loop blending out over 20 frames (0.65 m), and the
-- movement parameter's SprintEndFirstSpeedRate 0.3 (0.13 m). So the clip is started where its steps are over and the body
-- only settles (STOP_FROM of it), the blend takes 12 frames, and the rate is 0: 0.47 m, standing after 0.2 s.
-- CompleteUnderWaterSpeedRate (the pace fully under water) is 0.35 in first person and 0.5 in third. The game copies it from
-- the settings once, when the player is set up (PlayerMovementWaterTPS.initParameter), and only the copy counts: it is
-- the copy that is set (2026-12-28; until v0.8.2 the setting was, which a player set up only once missed).
-- Not measured in water.
-- AngleFollowSec (0.2 / 1.0: how the third-person body turns toward where it walks) stays the game's: it is how the
-- body looks, not how fast the player goes.
-- It applies whenever we play in third person, with or without a friend (owner: third person matched to first).
-- Chris in his own chapter (pl2000) has the same settings (PlayerConfigurePl1001) and the same clips: matched as Ethan is (2026-12-27: stop 0.29 /
-- 0.30 m, first person 0.33 / 0.34). Every weapon has its own end clip, all named *_Sprint_L_End / _R_End: 0.35-0.53 m (t_sprint_guns.py).
-- A third-person character with other settings (Rose) is left as the game has it.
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
    ["playerMovementConfig.AccelSec"] = 0.25,
    ["playerMovementConfig.DeccelSec"] = 0.25,
    ["water.<completeUnderWaterSpeedRate>k__BackingField"] = 0.35,     -- (on the movement's water object: see the top)
    -- (these two are not first person's values but what makes the stop as long as first person's)
    ["movement.<DashToDashEndInterFrame>k__BackingField"] = 12.0,      -- frames of blend from the sprint into its end clip (the game's 20)
    ["movementParam.SprintEndFirstSpeedRate"] = 0.0,                   -- pace added at the end of a sprint (the game's 0.3)
}
local STOP_FROM = 0.48                             -- of the end clip: from here on its steps are over
local MEASURED = "app.PlayerConfigurePl1001"      -- Ethan and Chris in third person: the one whose settings were measured
local CHECK_EVERY = 1.0                            -- s

coop8_pace = coop8_pace or {}
local P = coop8_pace
P.orig = P.orig or {}           -- path -> the game's own third-person value, as first seen
P.writes = P.writes or 0
P.ticks = P.ticks or 0          -- looks taken (the test checks the script ran in a first-person game too)
P.other_seen = P.other_seen or {}

-- What to write: path -> first person's value, for each value that could be read and differs. Third person only.
-- A 0 is a player the game is still setting up (the pace under water, bots 2026-12-28): left till the next look, or it would
-- be kept as the game's own value and put back at a script reset.
function coop8_pace_changes(current, tps)
    local out = {}
    if not tps then return out end
    for path, want in pairs(FIRST_PERSON) do
        local v = current[path]
        if type(v) == "number" and v ~= 0 and math.abs(v - want) > 0.001 then out[path] = want end
    end
    return out
end

-- Where a clip that has just begun is to go on from: a sprint's end clip, at its start -> the frame; else nil. Pure.
function coop8_pace_stop_frame(name, frame, last)
    if not (name and frame and last) or not name:find("_Sprint_%a_End") then return nil end
    local to = last * STOP_FROM
    return last > 0 and frame < to and to or nil
end

local function tps_mode()
    local td = sdk.find_type_definition("app.UtilApp")
    local m = td and td:get_method("isTPSGameMode")
    return m ~= nil and safe(m.call, m, nil) == true
end
-- Our player's movement settings, when the player is the one measured (nil otherwise): what holds them, by the first word of a path.
local function movement_config()
    local pm = sdk.get_managed_singleton("app.PropsManager")
    local go = pm and safe(pm.get_field, pm, "<Player>k__BackingField")
    local comps = go and safe(go.call, go, "get_Components")
    local found, move
    for _, c in ipairs(comps and safe(coop8_elements, comps) or {}) do
        local tn = safe(function() return c:get_type_definition():get_full_name() end) or ""
        if tn:find("^app%.PlayerUpdater") then move = safe(c.call, c, "get_playerMovement") end
        if tn:find("^app%.PlayerConfigure") then
            if tn == "app.PlayerConfigureFPS" then return nil end     -- (a first-person moment)
            if tn ~= MEASURED then
                if not P.other_seen[tn] then P.other_seen[tn] = true log("third person as " .. tn .. ": its pace stays the game's (not measured)") end
                return nil
            end
            local cfg = safe(c.get_field, c, "configuration")
            found = cfg and safe(cfg.get_field, cfg, "movementConfiguration")
        end
    end
    if not found then return nil end
    local param = move and safe(move.call, move, "get_playerMovementParam")
    local water = move and safe(move.get_field, move, "PlayerMovementWater")
    return { get_field = function(_, sub)
        if sub == "movement" then return move elseif sub == "movementParam" then return param elseif sub == "water" then return water end
        return found:get_field(sub)
    end }, go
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
    P.go = nil
    if not tps_mode() then return end
    local mc, go = movement_config()
    if not mc then return end
    P.go = go                      -- (the sprint's end clip is looked for on this one)
    local cur, objs = read_all(mc)
    for path, want in pairs(coop8_pace_changes(cur, true)) do
        local _, field = split(path)
        if P.orig[path] == nil then P.orig[path] = cur[path] end
        if pcall(objs[path].set_field, objs[path], field, want) then
            P.writes = P.writes + 1
            log(string.format("third person: %s %.3f -> %.3f (to go as first person does)", path, cur[path], want))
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

-- The sprint's end clip, before the frame's motion: started where its steps are over (see the top). Our own player only, the
-- one the last look (apply) found to be the measured one; a player put in another body since has none till the next look.
local function stop_short()
    if not P.go then return end
    local pm = sdk.get_managed_singleton("app.PropsManager")
    local go = pm and pm:get_field("<Player>k__BackingField")
    if go ~= P.go or not coop8_alive(go) then P.go, P.clip = nil, nil return end
    local mo = go:call("getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
    local l = mo and mo:call("getLayer", 0)
    local n = l and l:call("get_HighestWeightMotionNode")
    local id = n and n:call("get_MotionID")
    if id == P.clip then return end
    P.clip = id
    local to = n and coop8_pace_stop_frame(n:call("get_MotionName"), l:call("get_Frame"), l:call("get_EndFrame"))
    if to then l:call("set_Frame", to + 0.0) P.stops = (P.stops or 0) + 1 end
end
re.on_pre_application_entry("UpdateMotion", function()
    if coop8_pace_gen ~= GEN then return end
    local ok, err = pcall(stop_short)
    if not ok and P.err ~= tostring(err) then P.err = tostring(err) log("the sprint's stop: " .. P.err) end
end)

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
