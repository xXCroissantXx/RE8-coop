-- coop8_rocket.lua: village-coop, the Gyrojet pistol's rocket in the friend's game (2026-12-22; before: only the muzzle flash).
-- The game flies a small object of its own (app.GrenadeBullet "ri3115_Bullet_00", hung on the shot's app.BulletDefault) and only in the
-- game of the player who has the pistol. So that game says where it starts, its way and its speed, then where it ended, and the friend's
-- flies one there: the same model and trail, no hit (the damage goes by the enemies' health as ever). Everybody has its files, the
-- pistol's owner or not.
--   wrkt <n> <x y z> <way x y z> <speed>        a rocket leaves (metres a second: the game moves it a set distance a frame)
--   wrke <n> <x y z>                            it ended there
-- Pure:
--   coop8_rocket_line(n, from, way, step, el)   the first line; step: metres a frame, el: this frame's seconds; nil: nothing flies
--   coop8_rocket_parse(text)                    -> { id, x, y, z, dx, dy, dz, v } or nil
--   coop8_rocket_at(r, t)                       its place t s on, and is it over (r.stop: where it ended, once heard, at r.stop.t: over
--                                               a moment later at the latest - a slow frame at the shot makes it seem slow)
--   coop8_rocket_turn(r)                        its nose along its way: w, x, y, z
local GEN = (coop8_rocket_gen or 0) + 1
coop8_rocket_gen = GEN
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local ref_log = log
local function log(msg) if ref_log then pcall(ref_log.info, "[coop8_rocket] " .. tostring(msg)) end end
local MODEL = "Character/It/it03/503/it03_503_Gyrojetbullet"
local TRAIL = "vfx/provider/epv_ResouceItem/epv_ri3XXX/epv_ri3115/epvc_0005_ri3115_01.pfb"      -- its effect 0/0
local LONGEST, FASTEST, MOST, LAG = 6.0, 1000, 3, 0.25      -- s in the air (100 m at 30 frames a second: 4.8), m/s, at once, s
local OLD = coop8_rocket
coop8_rocket = { sent = 0, flown = 0, pool = {}, air = {} }
local R = coop8_rocket

function coop8_rocket_line(n, from, way, step, el)
    if not el or el <= 0 or not step or step <= 0 then return nil end
    local d = math.sqrt(way.x ^ 2 + way.y ^ 2 + way.z ^ 2)
    if not (d > 0.01) then return nil end
    return string.format("wrkt %d %.2f %.2f %.2f %.4f %.4f %.4f %.1f", n, from.x, from.y, from.z, way.x / d, way.y / d, way.z / d, step / el)
end
local function numbers(text, word, count)
    local w = {}
    for k in tostring(text):gmatch("%S+") do w[#w + 1] = k end
    if w[1] ~= word or #w ~= count + 1 then return nil end
    local v = {}
    for i = 1, count do
        local n = tonumber(w[i + 1])
        if not n or n ~= n or math.abs(n) > 1e7 then return nil end
        v[i] = n
    end
    return v
end
function coop8_rocket_parse(text)
    local v = numbers(text, "wrkt", 8)
    if not v or v[8] <= 0 or v[8] > FASTEST then return nil end
    if math.abs(v[5] ^ 2 + v[6] ^ 2 + v[7] ^ 2 - 1) > 0.01 then return nil end
    return { id = v[1], x = v[2], y = v[3], z = v[4], dx = v[5], dy = v[6], dz = v[7], v = v[8] }
end
function coop8_rocket_at(r, t)
    local far, s = r.v * math.max(t, 0), r.stop
    if s and far >= math.sqrt((s.x - r.x) ^ 2 + (s.y - r.y) ^ 2 + (s.z - r.z) ^ 2) then return s, true end
    if s and s.t and t - s.t > LAG then return s, true end
    return { x = r.x + r.dx * far, y = r.y + r.dy * far, z = r.z + r.dz * far }, t > LONGEST
end
function coop8_rocket_turn(r)
    local yaw, pitch = math.atan(r.dx, r.dz) / 2, -math.asin(math.max(-1, math.min(1, r.dy))) / 2
    local cy, sy, cp, sp = math.cos(yaw), math.sin(yaw), math.cos(pitch), math.sin(pitch)
    return cy * cp, cy * sp, sy * cp, -sy * sp
end

-- our rockets, told -------------------------------------------------------------------------------------------------
local app, app_td = sdk.get_native_singleton("via.Application"), sdk.find_type_definition("via.Application")
local function frame_seconds() return safe(sdk.call_native_func, app, app_td, "get_ElapsedSecond()") end
local ours, number = {}, 0                                   -- the rocket's own object (address) -> its number, while it flies
coop8_rocket_on_start = function(args)
    if coop8_rocket_gen ~= GEN or not coop8_send_event then return end
    local go = sdk.to_managed_object(args[3])
    local shot = go:call("getComponent(System.Type)", sdk.typeof("app.BulletDefault"))
    local tr = go:call("get_Transform")
    number = number % 9999 + 1
    local text = coop8_rocket_line(number, tr:call("get_Position"), tr:call("get_Rotation") * Vector3f.new(0, 0, 1),
        shot:get_field("DistancePerUpdate"), frame_seconds())
    if not text then return end
    ours[sdk.to_int64(args[2])] = number
    R.sent = R.sent + 1
    coop8_send_event(text)
end
coop8_rocket_on_end = function(args)
    local k = sdk.to_int64(args[2])
    local n = ours[k]
    if coop8_rocket_gen ~= GEN or not n then return end      -- (the game puts one away more than once)
    ours[k] = nil
    local p = sdk.to_managed_object(args[2]):call("get_GameObject"):call("get_Transform"):call("get_Position")
    if coop8_send_event then coop8_send_event(string.format("wrke %d %.2f %.2f %.2f", n, p.x, p.y, p.z)) end
end
if not coop8_rocket_hooked then
    coop8_rocket_hooked = true
    local td = sdk.find_type_definition("app.GrenadeBullet")
    local function watch(name, call)
        local m = td and td:get_method(name)
        if not m then log("no " .. name .. " in this game") return end
        sdk.hook(m, function(args)
            local ok, err = pcall(call, args)
            if not ok and (not coop8_err_new or coop8_err_new("rocket " .. name, err)) then log(name .. ": " .. tostring(err)) end
        end, function(r) return r end)
    end
    watch("activateGyrojet", function(a) if coop8_rocket_on_start then coop8_rocket_on_start(a) end end)
    watch("deactivateGyrojet", function(a) if coop8_rocket_on_end then coop8_rocket_on_end(a) end end)
end

-- a friend's, flown here ---------------------------------------------------------------------------------------------
local function in_play() return coop8_in_play == nil or coop8_in_play() == true end
local function trail_of(go)                                  -- its own effect manager with the rocket's effect data (as the friend's guns)
    local pf = sdk.create_instance("via.Prefab"):add_ref()
    pf:call("set_Path", TRAIL) pf:call("set_Standby", true)
    local fx = go:call("createComponent(System.Type)", sdk.typeof("via.effect.script.ObjectEffectManager")):add_ref()
    safe(fx.call, fx, ".ctor()")
    fx:set_field("DataContainer", pf) fx:set_field("DataContainerPath", TRAIL)
    return fx
end
local request, FX0, NOWHERE, STRAIGHT = nil, nil, Vector3f.new(0, 0, 0), Quaternion.new(1, 0, 0, 0)
for _, m in ipairs(sdk.find_type_definition("via.effect.script.ObjectEffectManager"):get_methods()) do
    local ps = m:get_param_types()
    if m:get_name() == "requestEffect" and #ps == 6 and ps[2]:get_full_name() == "via.vec3" then request = m end
end
FX0 = ValueType.new(sdk.find_type_definition("via.effect.script.EffectID"))
FX0:set_field("DataContainerIndex", -1) FX0:set_field("ContainerID", 0) FX0:set_field("ElementID", 0)
-- Made ahead, one a frame, once a friend has the pistol in hand: the first rocket is over within a tenth of a second.
local function stock()
    if R.failed or #R.pool >= MOST or not coop8_weapons_file_ready or not coop8_weapons_file_ready(MODEL) then return end
    local pm = sdk.get_managed_singleton("app.PropsManager")
    local me = pm and safe(pm.get_field, pm, "<Player>k__BackingField")
    local folder = me and safe(me.call, me, "get_Folder")
    local go = folder and coop8_weapons_rest_model("coop8_friend_rocket", MODEL, folder)
    if not go then R.failed = folder ~= nil return end
    local fx = safe(trail_of, go)
    R.pool[#R.pool + 1] = { go = go, tr = go:call("get_Transform"), fx = fx }
    log("a rocket ready (" .. #R.pool .. " of " .. MOST .. (fx and "" or ", no trail") .. ")")
end
local function put_away(o)
    if coop8_alive(o.go) then                                -- (gone with a load, its trail is too: not asked)
        if o.trail then pcall(o.trail.call, o.trail, "finishAll") end
        pcall(o.go.call, o.go, "set_DrawSelf", false)
    end
    o.trail, o.busy = nil, nil
end
local function place(o, p, r)
    o.tr:call("set_Position", Vector3f.new(p.x, p.y, p.z))
    o.tr:call("set_Rotation", Quaternion.new(coop8_rocket_turn(r)))
end
local function clock() return coop8_draw_clock and coop8_draw_clock() or os.clock() end
local function launch(r)
    for _, o in ipairs(R.pool) do
        if not o.busy and coop8_alive(o.go) then
            o.busy, r.o, r.t = true, o, clock()
            place(o, r, r)
            o.go:call("set_DrawSelf", true)
            if o.fx and request then
                o.trail = safe(request.call, request, o.fx, FX0, NOWHERE, STRAIGHT, o.go, nil, nil)
                if o.trail then o.trail = safe(o.trail.add_ref, o.trail) end
            end
            R.air[r.key] = r
            R.flown = R.flown + 1
            return
        end
    end
end
local function fly()
    local now = clock()
    for key, r in pairs(R.air) do
        local p, over = coop8_rocket_at(r, now - r.t)
        if over or not coop8_alive(r.o.go) then R.air[key] = nil put_away(r.o) else place(r.o, p, r) end
    end
end
local wanted = false                                         -- a friend has held the pistol
for _, w in ipairs({ "wrkt", "wrke" }) do if coop8_ev_any then coop8_ev_any[w] = true end end
coop8_event_handlers = coop8_event_handlers or {}
coop8_event_handlers[#coop8_event_handlers + 1] = function(text, from)
    if coop8_rocket_gen ~= GEN then return end
    if text:find("^wequip .*Gyrojet") then wanted = true return end
    if text:find("^wrkt ") then
        wanted = true
        local r = coop8_rocket_parse(text)
        if r and in_play() then r.key = tostring(from or 1) .. ":" .. r.id launch(r) end
    elseif text:find("^wrke ") then
        local v = numbers(text, "wrke", 4)
        local r = v and R.air[tostring(from or 1) .. ":" .. v[1]]
        if r then r.stop = { x = v[2], y = v[3], z = v[4], t = clock() - r.t } end
    end
end
local function each_frame()
    if coop8_rocket_gen ~= GEN or not wanted then return end
    if not in_play() then return end
    for i = #R.pool, 1, -1 do if not coop8_alive(R.pool[i].go) then table.remove(R.pool, i) end end      -- (a load takes them)
    stock()
    fly()
end
re.on_pre_application_entry("LateUpdateBehavior", (coop8_guard or function(_, f) return f end)("rocket", each_frame))
local function clear(t) for _, o in ipairs(t and t.pool or {}) do put_away(o) if coop8_alive(o.go) then pcall(o.go.call, o.go, "destroy", o.go) end end end
clear(OLD)                                                   -- (a reload: the previous copy's)
pcall(re.on_script_reset, function() if coop8_rocket_gen == GEN then clear(R) end end)
log("loaded (generation " .. GEN .. ")")
