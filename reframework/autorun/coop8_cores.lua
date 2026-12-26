-- coop8_cores.lua: village-coop, the Executioner of Shadows of Rose (em1600; v0.6.4). Only his three cores (back, front, leg) can be hurt, each
-- with a health of its own (app.Em1600.Em1600CoreController); his own health never moves, so coop8_enemies.lua had nothing to share: every
-- game counted only its own player's shots (bots 2026-12-23: A's 200 on one core and B's 300 on another, neither seen by the other). Breaking
-- them is what moves his fight on. And they open only in the game that runs him, so the other player had nothing to shoot at.
-- Events:
--   ecore <id> <n> <damage> <health>   our player's shots on core n, and its health then (-1: broken; damage 0: the re-sync)
--   eopen <id> <n> <1|0>               core n is open / closed in the game that runs him
-- The finishing shot: a core breaks only while his move allows it (app.Em1600.Em1600Core.canCoreDie), else it stays at 1. His copy makes no
-- moves of its own, so the friend's last shot was refused for good: it goes to the game that runs him, and what broke there breaks here.
-- SAFETY RULE (coop8_enemies.lua): only enemies confirmed by validate() are touched; pcall around every game call.
-- Pure:
--   coop8_cores_look(s, hp, now)        -> what our own player took from it since the last look, or nil. s: that core's record
--   coop8_cores_tell(did, tried, copy)  -> what to tell of it (tried: a shot of ours that should have broken it, refused here)
--   coop8_cores_keep(s, hp, ago, broken) -> is what is owed still tried (ago: s since it came; broken: broken there)
--   coop8_cores_take(s, hp, did, there) -> how much is to be put on it now for the friend (all that is still owed), or nil
local GEN = (coop8_cores_gen or 0) + 1
coop8_cores_gen = GEN
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local ref_log = log
local function log(msg) if ref_log then pcall(ref_log.info, "[coop8_cores] " .. tostring(msg)) end end
local LOOK_EVERY, LAND_S = 0.1, 0.5

function coop8_cores_look(s, hp, now)
    local was = s.hp
    s.hp, s.owe = hp, s.owe or 0
    if not was then return nil end
    if hp > was + 0.5 then s.owe = 0 return nil end      -- (whole again)
    local fell = was - hp
    local theirs = math.min(fell, s.owe)
    s.owe = s.owe - theirs
    return fell - theirs > 0.5 and fell - theirs or nil
end
function coop8_cores_take(s, hp, did, there)
    local base = hp - (s.owe or 0)
    local to = there < 0 and 0 or did > 0 and math.max(0, math.min(there, base - did)) or there
    if hp <= 0 or to >= base - 0.5 then return nil end
    s.owe = hp - to
    return s.owe
end

function coop8_cores_tell(did, tried, copy)
    if tried and copy then return (did or 0) + 1 end
    return did
end
function coop8_cores_keep(s, hp, ago, broken) return broken == true or hp > 1.5 or ago < 1.5 end

-- Every shot that should break a core asks these two: the core's own canDie, and in it his canCoreDie. One hook each for the game's life;
-- each load's functions replace the last.
local dc_of, asked_ours
local asked, breaks = nil, {}          -- (the core asking now; core address -> { tried = our shot was refused, force = broken there })
function coop8_cores_on_ask(c, info)
    asked = c:get_address()
    local own = dc_of(c):get_field("ManualDamageInfo")
    asked_ours = not (own and info and own:get_address() == info:get_address())
end
function coop8_cores_on_answer(yes)
    local b = asked and breaks[asked]
    if b and b.force then return true end
    if b and not yes and asked_ours then b.tried = true end
    return yes
end
if not coop8_cores_hooked then
    local cc, core = sdk.find_type_definition("app.Em1600.Em1600CoreController"), sdk.find_type_definition("app.Em1600.Em1600Core")
    local m1, m2 = cc and cc:get_method("canDie"), core and core:get_method("canCoreDie")
    if m1 and m2 then
        coop8_cores_hooked = true
        sdk.hook(m1, function(args) pcall(coop8_cores_on_ask, sdk.to_managed_object(args[2]), sdk.to_managed_object(args[3])) end, function(ret) return ret end)
        sdk.hook(m2, function() end, function(ret)
            local yes = (sdk.to_int64(ret) & 1) == 1
            local ok, want = pcall(coop8_cores_on_answer, yes)
            if ok and want ~= yes then return sdk.to_ptr(want and 1 or 0) end
            return ret
        end)
    else log("the cores' canDie not found: a friend's last shot may be refused") end
end

-- In his real fight (Chapter10_1, flow c10_1_Boss) a broken core sends the story on: app.Em1600.Em1600Core.onCoreDie calls sendNext, whatever the
-- step is. With the friend's step here already, this game's own core, broken a second later, sent it one too far: his next cores never opened and the
-- fight had no end (bots 2026-12-24). The n-th broken core belongs to step n * 100. Pure.
function coop8_cores_step(node, broken) return tonumber(node) == nil or tonumber(node) <= broken * 100 end
local dying = nil                       -- (his core object, while its onCoreDie runs)
function coop8_cores_on_die(core) dying = core end
function coop8_cores_on_next(name)
    if not dying or name ~= "c10_1_Boss" then return false end
    local l, broken = dying:get_field("CoreList"), 0
    for i = 0, l:call("get_Count") - 1 do if l:call("get_Item", i):call("get_isDead") == true then broken = broken + 1 end end
    local node = (coop8_story_flows and coop8_story_flows() or {})[name]
    if coop8_cores_step(node, math.max(broken, 1)) then return false end
    log("core " .. broken .. " broken, the story is on " .. tostring(node) .. " already: not sent on again")
    return true
end
if not coop8_cores_step_hooked then
    local core, lf = sdk.find_type_definition("app.Em1600.Em1600Core"), sdk.find_type_definition("app.LevelFlowManager")
    local m1, m2 = core and core:get_method("onCoreDie"), lf and lf:get_method("sendNext")
    if m1 and m2 then
        coop8_cores_step_hooked = true
        sdk.hook(m1, function(args) pcall(coop8_cores_on_die, sdk.to_managed_object(args[2])) end, function(ret) pcall(coop8_cores_on_die, nil) return ret end)
        local skipped = false
        sdk.hook(m2, function(args)
            skipped = false
            local ok, skip = pcall(function() local s = sdk.to_managed_object(args[4]) return s ~= nil and coop8_cores_on_next(s:call("ToString()")) end)
            if ok and skip == true then skipped = true return sdk.PreHookResult.SKIP_ORIGINAL end
            if not ok then log("sendNext: " .. tostring(skip)) end
        end, function(ret) if skipped then return sdk.to_ptr(0) end return ret end)
    else log("onCoreDie or sendNext not found: his fight's story may be sent on twice") end
end

local function player()
    local pm = sdk.get_managed_singleton("app.PropsManager")
    return pm and safe(pm.get_field, pm, "<Player>k__BackingField")
end
function dc_of(c) return c:get_field("DamageController") end
-- his cores, by enemy -> the list kept on the enemy's own record (a new body: a new record)
local function cores_of(id, e)
    if not id:find("/em1600", 1, true) or e.dead then return nil end
    if e.cores and e.cores_gen == GEN then return e.cores end
    local core = e.up:call("get_characterCore")
    local l = core and core:get_field("CoreList")
    local n = l and l:call("get_Count") or 0
    if n == 0 then return nil end
    local out = {}
    for i = 0, n - 1 do
        local c, b = l:call("get_Item", i), {}
        breaks[c:get_address()] = b                    -- (over what a core of an earlier body left at that address)
        out[c:call("get_coreNo")] = { c = c, b = b }
    end
    e.cores, e.cores_gen = out, GEN
    return out
end
local function put(s, now)
    s.put_t = now
    dc_of(s.c):call("addManualDamage(via.GameObject, System.Single)", player(), s.owe + 0.0)
    if coop8_tough_exact then coop8_tough_exact(dc_of(s.c)) end      -- (as it was sent: coop8_tough.lua)
end
local function send(w) if coop8_send_event then coop8_send_event(w) end end
local function word(id, n, did, s) return string.format("ecore %s %d %.1f %.1f", id, n, did, s.c:call("get_isDead") == true and -1 or s.hp) end
local function look_at(id, e, now)
    local copy = coop8_enemies.puppets[id] ~= nil
    for n, s in pairs(cores_of(id, e) or {}) do
        local b = s.b
        local did = coop8_cores_tell(coop8_cores_look(s, dc_of(s.c):call("get_health"), now), b.tried, copy)
        b.tried = nil
        local broke = s.c:call("get_isDead") == true       -- (told once, whoever's shot it was: the other game's core falls with it)
        if did or broke and not s.broke then send(word(id, n, did or 0, s)) end
        s.broke = broke
        if s.owe > 0 and not coop8_cores_keep(s, s.hp, now - (s.owe_t or now), b.force) then s.owe = 0 end
        if s.owe > 0 and now - (s.put_t or 0) > LAND_S then put(s, now) end      -- (not taken yet: a menu open, or he takes nothing just now)
        local open = s.c:call("get_isOpen") == true
        if not copy then
            if open ~= (s.said or false) then s.said = open send(string.format("eopen %s %d %d", id, n, open and 1 or 0)) end
            s.open = nil
        else
            s.said = nil
            if s.open ~= nil and s.open ~= open and s.hp > 0 and now - (s.open_t or 0) > 1.0 then
                s.open_t = now
                -- (his own code allows them to open at a turn of his fight, which the copy doesn't have)
                if s.open and s.c:call("get_isPermitOpenCore") ~= true then s.c:call("requestPermitOpenCore") end
                s.c:call(s.open and "openCore" or "closeCore")
            end
        end
    end
end
local look_t = 0
re.on_frame(function()
    if coop8_cores_gen ~= GEN then return end
    local now = os.clock()
    if now - look_t < LOOK_EVERY and now >= look_t then return end
    look_t = now
    local E = coop8_enemies
    if not E or not E.tracked then return end
    local any = false
    for id in pairs(E.tracked) do if id:find("/em1600", 1, true) then any = true break end end
    if not any or not E.validate(now) then return end
    for id, e in pairs(E.tracked) do
        if id:find("/em1600", 1, true) then
            local ok, err = pcall(look_at, id, e, now)
            if not ok and (not coop8_err_new or coop8_err_new("cores", err)) then log("error: " .. tostring(err)) end
        end
    end
end)

coop8_resync_providers = coop8_resync_providers or {}
coop8_resync_providers[#coop8_resync_providers + 1] = function()
    local E = coop8_enemies
    if coop8_cores_gen ~= GEN or not E or not E.tracked or E.over_here() or not E.validate(os.clock()) then return nil end
    local out = {}
    for id, e in pairs(E.tracked) do
        for n, s in pairs(safe(cores_of, id, e) or {}) do
            local mx = safe(function() return dc_of(s.c):call("get_maxHealth") end)
            if s.hp and mx and s.hp < mx - 0.5 then out[#out + 1] = word(id, n, 0, s) end
            if s.said then out[#out + 1] = string.format("eopen %s %d 1", id, n) end
        end
    end
    return out
end
coop8_event_handlers = coop8_event_handlers or {}
coop8_event_handlers[#coop8_event_handlers + 1] = function(text)
    if coop8_cores_gen ~= GEN then return end
    local id, n, did, there = text:match("^ecore (%S+) (%d+) (-?[%d%.]+) (-?[%d%.]+)$")
    local oid, on, open = text:match("^eopen (%S+) (%d+) ([01])$")
    if not id and not oid then return end
    local E, now = coop8_enemies, os.clock()
    local e = E and E.tracked and E.tracked[id or oid]
    if not e or not E.validate(now) then return end
    local s = (safe(cores_of, id or oid, e) or {})[tonumber(n or on)]
    if not s then return end
    if oid then s.open = open == "1" return end
    local ok, err = pcall(function()
        local hp = dc_of(s.c):call("get_health")
        local ours = coop8_cores_look(s, hp, now)          -- (what our player did till now goes first)
        if ours then send(word(id, tonumber(n), ours, s)) end
        if tonumber(there) < 0 then s.b.force = true end
        if coop8_cores_take(s, hp, tonumber(did), tonumber(there)) then s.owe_t = now put(s, now) end
        if tonumber(there) < 0 then log("core " .. n .. " broken by the friend: " .. id) end
    end)
    if not ok then log("the friend's shot: " .. tostring(err)) end
end
if coop8_ev_words then coop8_ev_words(coop8_ev_any, "ecore eopen") end
log("loaded (generation " .. GEN .. ")")
