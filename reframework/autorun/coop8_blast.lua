-- coop8_blast.lua: village-coop, a friend's bombs, grenades, mines and air strikes seen and heard in the others' games (2026-12-29; before:
-- only the throw and the muzzle flash; what blew up did so in silence).
-- Every game keeps a few of each kind ready (app.ShellManager's stocks), with their effects and sounds. So the thrower's game says where its
-- own one is while it flies or lies there, and where it went off; the others show the same model there, then set one of their own spares off
-- on the spot: the flash and the sound only (never armed: no hit, no shake of its own; the damage goes by the enemies' health as ever).
--   wbomb <n> <kind> <x y z> <turn w x y z>     our bomb n is there (when it moved, ten times a second at most)
--   wbomb <n> gone                              it was taken up again
--   wblast <kind> <x y z> [n]                   one went off there (n: which of ours)
-- Pure:
--   coop8_blast_ours(owner, maker)              names of the two objects it belongs to: our player's or their weapon's
--   coop8_blast_line(kind, p, n), coop8_blast_parse(text)              -> { kind, x, y, z, n } or nil
--   coop8_blast_fly_line(n, kind or nil, p, q), coop8_blast_fly_parse(text)   -> { n, kind, x, y, z, qw, qx, qy, qz } or { n, gone } or nil
--   coop8_blast_told(last, p, now)              is its place to be said (again)
--   coop8_blast_anyone(now)                     is any friend here to be told
--   coop8_blast_spare(count, taken)             which of a stock's spare ones is lent (its place in the list), or nil
--   coop8_blast_stocks                          the game's stocks that are watched, the story's first (they lend the spares)
local GEN = (coop8_blast_gen or 0) + 1
coop8_blast_gen = GEN
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local ref_log = log
local function log(msg) if ref_log then pcall(ref_log.info, "[coop8_blast] " .. tostring(msg)) end end
local OLD = coop8_blast
coop8_blast = { said = 0, shown = 0, boomed = 0, pool = {}, air = {}, lit = {} }
local R = coop8_blast
-- the kinds, and the model of each (the missile has neither: it is the laser's own object)
local KINDS = {
    dynamite = { model = "Character/It/it01/300/it01_300_Bomb_Dynamite" },
    mine = { model = "Character/It/it01/301/it01_301_Bomb_Mine" },
    flash = { model = "Character/It/it01/302/it01_302_Bomb_Flash" },
    grenade = { model = "Character/It/it01/305/it01_305_Bomb_Chris01" },
    missile = {},
}
coop8_blast_stocks = {
    { kind = "dynamite", stock = "ThrowableDynamitetStock" }, { kind = "mine", stock = "BombStock" },
    { kind = "flash", stock = "FlashBangStock" }, { kind = "grenade", stock = "GrenadeBombStock" },
    { kind = "mine", stock = "MercenariesBombStock" },                                                    -- (The Mercenaries' own, there only)
    { kind = "grenade", stock = "MercenariesGrenadeBombStock", of = "MercenariesAdditionalShell" },
}
local EVERY, MOVED, AGAIN, WARM, BURN, MOST, FORGET = 0.1, 0.03, 10.0, 3, 4.0, 6, 25.0
-- s and m between two words about one; s till one lying still is told again (someone may have joined); frames a spare one is on before it goes off, s it is
-- lent for; models of a kind; s without a word till one is dropped (its owner has left)

function coop8_blast_ours(owner, maker)
    for _, n in pairs({ owner or false, maker or false }) do
        n = tostring(n)
        if n:find("^pl%d") or n:find("^wp%d") or n:find("^ri%d") then return true end
    end
    return false
end
local function sound(v, most) return v ~= nil and v == v and math.abs(v) <= most end
local function numbers(w, from, count)
    if #w < from + count - 1 then return nil end
    local v = {}
    for i = 1, count do
        v[i] = tonumber(w[from + i - 1])
        if not sound(v[i], 1e5) then return nil end
    end
    return v
end
local function words(text, first)
    local w = {}
    for k in tostring(text):gmatch("%S+") do w[#w + 1] = k end
    return w[1] == first and w or nil
end
function coop8_blast_line(kind, p, n)
    if not KINDS[kind] or not p or not (sound(p.x, 1e5) and sound(p.y, 1e5) and sound(p.z, 1e5)) then return nil end
    return string.format("wblast %s %.2f %.2f %.2f", kind, p.x, p.y, p.z) .. (n and " " .. n or "")
end
function coop8_blast_parse(text)
    local w = words(text, "wblast")
    local v = w and KINDS[w[2]] and (#w == 5 or #w == 6) and numbers(w, 3, #w - 2)
    if not v then return nil end
    return { kind = w[2], x = v[1], y = v[2], z = v[3], n = v[4] }
end
function coop8_blast_fly_line(n, kind, p, q)
    if not kind then return "wbomb " .. n .. " gone" end
    if not KINDS[kind] or not KINDS[kind].model or not p or not (sound(p.x, 1e5) and sound(p.y, 1e5) and sound(p.z, 1e5)) then return nil end
    return string.format("wbomb %d %s %.2f %.2f %.2f %.3f %.3f %.3f %.3f", n, kind, p.x, p.y, p.z, q.w, q.x, q.y, q.z)
end
function coop8_blast_fly_parse(text)
    local w = words(text, "wbomb")
    local n = w and tonumber(w[2])
    if not sound(n, 1e5) then return nil end
    if #w == 3 and w[3] == "gone" then return { n = n, gone = true } end
    local v = #w == 10 and KINDS[w[3]] and KINDS[w[3]].model and numbers(w, 4, 7)
    if not v or math.abs(v[4] ^ 2 + v[5] ^ 2 + v[6] ^ 2 + v[7] ^ 2 - 1) > 0.05 then return nil end
    return { n = n, kind = w[3], x = v[1], y = v[2], z = v[3], qw = v[4], qx = v[5], qy = v[6], qz = v[7] }
end
function coop8_blast_told(last, p, now)
    if not last then return true end
    if now - last.t >= AGAIN then return true end
    return now - last.t >= EVERY and (p.x - last.x) ^ 2 + (p.y - last.y) ^ 2 + (p.z - last.z) ^ 2 > MOVED ^ 2
end

local function in_play() return coop8_in_play == nil or coop8_in_play() == true end
function coop8_blast_anyone(now) return coop8_friends_here ~= nil and #coop8_friends_here(now) > 0 end
function coop8_blast_spare(count, taken)
    for i = 0, count - 1 do if not taken(i) then return i end end      -- (the game takes from the list's end: this one comes last)
    return nil
end
local held = {}                                              -- kept for good, each once (an engine object may be freed under a Lua hold)
local function keep(o)
    local a = o:get_address()
    if not held[a] then held[a] = true o:add_ref() end
    return o
end
local function name(o) return o and safe(o.call, o, "get_Name") end
-- the game's stocks: { kind, used = the list of those in use, free = of the spare ones } (asked again when the game has made them anew)
-- (every frame's look asks once a second: a load makes them anew, and asking for all of them was most of what this file cost)
local LOOK_EVERY, looked = 1.0, -100
local stocks = { at = nil }
local function look_up(t)                                    -- (t: the time, for a look that may be a second old; none: a fresh one)
    if t and t >= looked and t - looked < LOOK_EVERY then return stocks end
    looked = t or looked
    local m = sdk.get_managed_singleton("app.ShellManager")
    local now, at = {}, ""
    for i, w in ipairs(m and coop8_blast_stocks or {}) do
        local from = m
        if w.of then from = safe(m.get_field, m, w.of) end
        local s = from and safe(from.get_field, from, w.stock) or nil
        now[i] = s or false
        at = at .. (s and s:get_address() or 0) .. " "
    end
    if at ~= stocks.at then
        stocks = { at = at }
        for i, w in ipairs(coop8_blast_stocks) do
            local s = now[i]
            local used, free = s and safe(s.get_field, s, "UsedList"), s and safe(s.get_field, s, "FreeList")
            if used and free then stocks[#stocks + 1] = { kind = w.kind, stock = keep(s), used = keep(used), free = keep(free) } end
        end
    end
    return stocks
end

-- ours, told ---------------------------------------------------------------------------------------------------------
local ours, number = {}, 0                                   -- the bomb's address -> { n, kind, last, blew, seen }
local pass = 0
local function tell(text, quiet)                             -- (quiet: not in the log; its places come ten times a second)
    if text and coop8_send_event then R.said = R.said + 1 coop8_send_event(text, quiet) end
end
function coop8_blast_kept(t, there) return (there or next(t) == nil) and t or {} end      -- (nobody there: not looked at, and the pool's bombs are used again)
local function watch(now)
    pass = pass + 1
    for _, s in ipairs(look_up(now)) do
        for i = 0, (s.used:call("get_Count") or 0) - 1 do
            local b = s.used:call("get_Item", i)
            local key = b and b:get_address()
            local o = key and ours[key]
            if b and not o then
                local go = b:call("get_GameObject")
                o = { mine = coop8_blast_ours(name(b:call("get_attackOwner")), name(b:call("get_createOwner"))), kind = s.kind, tr = go and go:call("get_Transform") }
                if o.mine then number = number % 9999 + 1 o.n = number end
                ours[key] = o
            end
            if o then
                o.seen = pass
                if o.mine and o.tr and not o.blew then
                    local p = o.tr:call("get_Position")
                    if b:get_field("<isExplosion>k__BackingField") == true then
                        o.blew = true
                        tell(coop8_blast_line(o.kind, p, o.n))
                    elseif coop8_blast_told(o.last, p, now) then
                        o.last = { x = p.x, y = p.y, z = p.z, t = now }
                        tell(coop8_blast_fly_line(o.n, o.kind, p, o.tr:call("get_Rotation")), true)
                    end
                end
            end
        end
    end
    for key, o in pairs(ours) do
        if o.seen ~= pass then
            ours[key] = nil
            if o.mine and not o.blew then tell(coop8_blast_fly_line(o.n)) end
        end
    end
end
-- the grenade launcher's rounds and Chris's missile are objects of their own: told as they go off
coop8_blast_on_round = function(args)
    if coop8_blast_gen ~= GEN then return end
    local b = sdk.to_managed_object(args[2])
    if not coop8_blast_ours(nil, name(b:call("get_parentWeapon"))) then return end
    local kind = tostring(b:get_field("wwiseBulletType")):lower():find("flash") and "flash" or "grenade"
    tell(coop8_blast_line(kind, b:call("get_GameObject"):call("get_Transform"):call("get_Position")))
end
coop8_blast_on_missile = function(args)
    if coop8_blast_gen ~= GEN then return end
    tell(coop8_blast_line("missile", sdk.to_managed_object(args[2]):call("get_GameObject"):call("get_Transform"):call("get_Position")))
end
if not coop8_blast_hooked then
    coop8_blast_hooked = true
    local function hook(t, m, call)
        local td = sdk.find_type_definition(t)
        local f = td and td:get_method(m)
        if not f then log("no " .. t .. "." .. m .. " in this game") return end
        sdk.hook(f, function(args)
            if coop8_blast_quiet then return end              -- (one of our own spares, going off for a friend)
            local ok, err = pcall(call, args)
            if not ok and (not coop8_err_new or coop8_err_new("blast " .. m, err)) then log(m .. ": " .. tostring(err)) end
        end, function(r) return r end)
    end
    hook("app.GrenadeBullet", "callBulletExplodeEff", function(a) if coop8_blast_on_round then coop8_blast_on_round(a) end end)
    hook("app.LaserPointMissleCore", "callExplodeEff", function(a) if coop8_blast_on_missile then coop8_blast_on_missile(a) end end)
end

-- a friend's, here -----------------------------------------------------------------------------------------------------
local function put_away(o)
    if o and coop8_alive(o.go) then pcall(o.go.call, o.go, "set_DrawSelf", false) end
    if o then o.busy = nil end
end
local function model(kind)
    local pool = R.pool[kind] or {}
    R.pool[kind] = pool
    for i = #pool, 1, -1 do if not coop8_alive(pool[i].go) then table.remove(pool, i) end end      -- (a load takes them)
    for _, o in ipairs(pool) do if not o.busy then return o end end
    if #pool >= MOST or not coop8_weapons_file_ready or not coop8_weapons_file_ready(KINDS[kind].model) then return nil end
    local pm = sdk.get_managed_singleton("app.PropsManager")
    local me = pm and safe(pm.get_field, pm, "<Player>k__BackingField")
    local folder = me and safe(me.call, me, "get_Folder")
    local go = folder and coop8_weapons_rest_model("coop8_friend_bomb", KINDS[kind].model, folder)
    if not go then return nil end
    pool[#pool + 1] = { go = go, tr = go:call("get_Transform") }
    return pool[#pool]
end
local function fly(now, dt)
    local k = math.min(1, dt * 14)
    for key, a in pairs(R.air) do
        if a.o and not coop8_alive(a.o.go) then a.o = nil end
        if not a.o then
            a.o = model(a.kind)
            if a.o then a.o.busy = true a.px, a.py, a.pz = a.x, a.y, a.z a.o.go:call("set_DrawSelf", true) R.shown = R.shown + 1 end
        end
        if a.o then
            a.px, a.py, a.pz = a.px + (a.x - a.px) * k, a.py + (a.y - a.py) * k, a.pz + (a.z - a.pz) * k
            a.o.tr:call("set_Position", Vector3f.new(a.px, a.py, a.pz))
            a.o.tr:call("set_Rotation", Quaternion.new(a.qw, a.qx, a.qy, a.qz))
        end
        if now - a.t > FORGET then R.air[key] = nil put_away(a.o) end      -- (its end was never heard)
    end
end
-- The missile is one object: asked for again while it's lent, that loan starts over there, and what it was before is kept (each putting back
-- what it found, the second left it switched on for good). lit: the loans, key: the object's. -> that loan, or nil. Pure.
function coop8_blast_again(lit, key, at)
    for _, l in ipairs(lit) do
        if l.key == key then l.n, l.t, l.at = 0, nil, at return l end
    end
end
local missile = nil
local function spare(kind)
    if kind == "missile" then
        if not (missile and coop8_alive(missile)) then
            local s = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
            local l = s and safe(s.call, s, "findComponents(System.Type)", sdk.typeof("app.LaserPointMissleCore"))
            missile = l and (coop8_elements(l) or {})[1] or nil
            if missile then missile = missile:add_ref() end
        end
        return missile
    end
    for _, s in ipairs(look_up()) do
        if s.kind == kind then
            local i = coop8_blast_spare(s.free:call("get_Count") or 0, function(k)
                local b = s.free:call("get_Item", k)
                for _, l in ipairs(R.lit) do if b and l.b:get_address() == b:get_address() then return true end end
                return not b
            end)
            if i then return s.free:call("get_Item", i) end
        end
    end
end
local function light(v)
    local b = spare(v.kind)
    local go = b and b:call("get_GameObject")
    if not go then return end
    local key, at = b:get_address(), Vector3f.new(v.x, v.y, v.z)
    if coop8_blast_again(R.lit, key, at) or #R.lit >= 8 then return end
    R.lit[#R.lit + 1] = { key = key, b = keep(b), go = keep(go), at = at, n = 0, kind = v.kind, was = { go:call("get_UpdateSelf"), go:call("get_DrawSelf") } }
end
local function in_use(l)
    if l.kind == "missile" then return l.b:call("get_isActive") == true end
    return l.b:get_field("IsActive") == true
end
local function burn(now)
    for i = #R.lit, 1, -1 do
        local l = R.lit[i]
        if not coop8_alive(l.go) then table.remove(R.lit, i)
        elseif in_use(l) then                                -- (our own player's now: it's to be seen)
            if l.mesh then l.mesh:call("set_Enabled", true) end
            table.remove(R.lit, i)
        else
            l.n = l.n + 1
            if l.n == 1 then
                l.go:call("get_Transform"):call("set_Position", l.at)
                l.go:call("set_UpdateSelf", true) l.go:call("set_DrawSelf", true)
            elseif l.n == WARM then
                local mesh = l.kind ~= "missile" and l.go:call("getComponent(System.Type)", sdk.typeof("via.render.Mesh"))
                l.mesh = mesh and mesh:call("get_Enabled") == true and mesh or nil
                if l.mesh then l.mesh:call("set_Enabled", false) end
                coop8_blast_quiet = true
                local ok, err = pcall(function() l.b:call("callExplodeEff") l.b:call("callExplodeSE") end)
                coop8_blast_quiet = nil
                l.t = now
                R.boomed = R.boomed + 1
                if not ok then log("not set off: " .. tostring(err)) end
            elseif l.t and now - l.t > BURN then
                if l.mesh then l.mesh:call("set_Enabled", true) end
                l.go:call("set_UpdateSelf", l.was[1]) l.go:call("set_DrawSelf", l.was[2])
                table.remove(R.lit, i)
            end
        end
    end
end
if coop8_ev_words then coop8_ev_words(coop8_ev_any, "wbomb wblast") end
coop8_event_handlers = coop8_event_handlers or {}
coop8_event_handlers[#coop8_event_handlers + 1] = function(text, from)
    if coop8_blast_gen ~= GEN or not (text:find("^wbomb ") or text:find("^wblast ")) then return end
    if coop8_friend_apart and coop8_friend_apart(from or 1) then return end                 -- (in another chapter: not of this place)
    from = tostring(from or 1) .. ":"
    local b = coop8_blast_fly_parse(text)
    local v = not b and coop8_blast_parse(text)
    if not in_play() then return end
    if b then
        local key = from .. b.n
        local a = R.air[key]
        if b.gone then R.air[key] = nil put_away(a and a.o) return end
        if a and a.kind ~= b.kind then put_away(a.o) a = nil end
        if a then for _, k in ipairs({ "x", "y", "z", "qw", "qx", "qy", "qz" }) do a[k] = b[k] end else a = b R.air[key] = b end
        a.t = os.clock()
    elseif v then
        local key = v.n and from .. v.n
        if key and R.air[key] then put_away(R.air[key].o) R.air[key] = nil end
        light(v)
    end
end
local errs = 0
local function part(name, f, ...)                            -- (each on its own: one that fails leaves the others' things tidy)
    local ok, err = pcall(f, ...)
    if not ok and errs < 5 then errs = errs + 1 log(name .. " error: " .. tostring(err)) end
end
local last = nil
local anyone, anyone_t = false, -100
local function each_frame()
    if coop8_blast_gen ~= GEN then return end
    local now = os.clock()
    local dt = last and now - last or 0
    last = now
    if not in_play() then
        for key, a in pairs(R.air) do R.air[key] = nil put_away(a.o) end
        for _, o in pairs(ours) do if o.mine and not o.blew then tell(coop8_blast_fly_line(o.n)) end end      -- (a load takes ours)
        ours, looked, anyone_t = {}, -100, -100
        return
    end
    if now - anyone_t > 0.25 then anyone_t, anyone = now, coop8_blast_anyone(now) end
    ours = coop8_blast_kept(ours, anyone)
    if anyone then part("watch", watch, now) end
    if next(R.air) then part("fly", fly, now, dt) end
    if #R.lit > 0 then part("burn", burn, now) end
end
re.on_pre_application_entry("LateUpdateBehavior", function() part("frame", each_frame) end)
local function clear(t)
    for _, pool in pairs(t and t.pool or {}) do for _, o in ipairs(pool) do put_away(o) if coop8_alive(o.go) then pcall(o.go.call, o.go, "destroy", o.go) end end end
end
clear(OLD)                                                   -- (a reload: the previous copy's)
pcall(re.on_script_reset, function() if coop8_blast_gen == GEN then clear(R) end end)
log("loaded (generation " .. GEN .. ")")
