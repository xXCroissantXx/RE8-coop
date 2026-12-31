-- player_bot.lua (dev only): a test game played through a controller, like a person: walks along the game's own walking map (the enemies' navmesh), turns the camera at a human pace,
-- opens doors, presses prompts. Needs bot_prelude.lua. Everything goes in as controller input (a stand-in GamePadDevice in the game's merged pad), so no window focus is needed.
--   PB.go(x, y, z, r)   walk there (r: how near, 1.2)      PB.press(name, s)   hold a button (A B X Y LB RB LT RT L3 R3 UP DOWN LEFT RIGHT)      PB.stop()      PB.say() what it's doing
_G.PB = _G.PB or { hold = {}, log = {} }
local P = _G.PB
P.gen = (P.gen or 0) + 1
local GEN = P.gen
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local BT = sdk.find_type_definition("via.hid.GamePadButton")
local function bit(n) local f = BT:get_field(n) return f and math.floor(tonumber(f:get_data(nil)) or 0) or 0 end
P.BIT = { A = bit("RDown"), B = bit("RRight"), X = bit("RLeft"), Y = bit("RUp"), LB = bit("LTrigTop"), RB = bit("RTrigTop"), LT = bit("LTrigBottom"), RT = bit("RTrigBottom"),
    L3 = bit("LStickPush"), R3 = bit("RStickPush"), UP = bit("LUp"), DOWN = bit("LDown"), LEFT = bit("LLeft"), RIGHT = bit("LRight"), OK = bit("Decide"), BACK = bit("Cancel"), START = bit("CRight"), MAP = bit("CLeft") }
if not P.dev then P.dev = sdk.create_instance("via.hid.GamePadDevice", true) P.dev:add_ref_permanent() end
if not P.hooked then
    P.hooked = true
    sdk.hook(sdk.find_type_definition("app.HIDPadManager"):get_method("doUpdate"), function(args)
        local P = _G.PB
        if not P.on then return end
        pcall(function()
            local pad = sdk.to_managed_object(args[2]):call("get_mergedPad")
            if pad and pad:get_field("Device") ~= P.dev then pad:set_field("Device", P.dev) end
            P.feed()
        end)
    end, function(r) return r end)
    -- the camera, just before the game's own update of it
    re.on_pre_application_entry("UpdateBehavior", function() local P = _G.PB if P.on and P.tick then local ok, e = pcall(P.tick) if not ok then P.err = e end end end)
end
local lx, ly, rx, ry = 0, 0, 0, 0
function P.feed()
    local now, b = os.clock(), 0
    for n, t in pairs(P.hold) do if t > now then b = b | (P.BIT[n] or 0) else P.hold[n] = nil end end
    local d = P.dev
    d:call("set_Button", b)
    for _, s in ipairs({ "set_AxisL", "set_RawAxisL" }) do d:call(s, Vector2f.new(P.lx or 0, P.ly or 0)) end
    for _, s in ipairs({ "set_AxisR", "set_RawAxisR" }) do d:call(s, Vector2f.new(P.rx or 0, P.ry or 0)) end
    d:call("set_AnalogL", (P.hold.LT and 1.0 or 0.0)) d:call("set_AnalogR", (P.hold.RT and 1.0 or 0.0))
    P.fed = (P.fed or 0) + 1
end
function P.press(n, s) P.hold[n] = os.clock() + (s or 0.15) return n end
function P.note(s) P.log[#P.log + 1] = string.format("%.1f %s", os.clock(), s) if #P.log > 80 then table.remove(P.log, 1) end end

-- The walking map ----------------------------------------------------------------------------------------------
local function scene() return sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene") end
local function maps()
    local nm = sdk.get_managed_singleton("app.NavigationManager")
    local out = {}
    local r = nm and safe(nm.call, nm, "getMapNames")
    for _, n in ipairs(r and safe(r.get_elements, r) or {}) do out[#out + 1] = tostring(n:call("ToString")) end
    return out
end
P.maps = maps
local function surface(name)
    P.surf = P.surf or {}
    local s = P.surf[name]
    if s and coop8_alive(s) then return s end
    local go = sdk.find_type_definition("via.GameObject"):get_method("create(System.String)"):call(nil, "coop8_bot_nav")
    s = go:call("createComponent(System.Type)", sdk.typeof("via.navigation.NavigationSurface"))
    s:add_ref() s:call("set_MapName", name)
    P.surf[name] = s
    return s
end
P.surface = surface
local function len(ax, ay, az, bx, by, bz) return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2 + (az - bz) ^ 2) end
local VF = Vector3f.new
-- The map as a graph, read once a map, a little a frame (P.graphs[name].ready); our own search over it keeps clear of the places where a person got stuck: the map is the
-- enemies', and the baby's goes over the beds.
P.graphs, P.blocks = P.graphs or {}, P.blocks or {}
local function read_graph(name, node)
    local G = P.graphs[name]
    if G or not node then return G end
    G = { n = {}, q = { node }, qi = 1, count = 0, ready = false }
    P.graphs[name] = G
    G.n[node:call("get_ID")] = false
    return G
end
local function grow(G, ms)
    local t0 = os.clock()
    while G.qi <= #G.q and os.clock() - t0 < ms / 1000 do
        for _ = 1, 10 do
            local nd = G.q[G.qi]
            if not nd then break end
            G.q[G.qi] = false G.qi = G.qi + 1
            local p, r = nd:call("get_Pos"), { nb = {} }
            if not p then          -- (its area went while the map was being read: read afresh when it is back)
                for k, v in pairs(P.graphs) do if v == G then P.graphs[k] = nil end end
                P.note("map lost while being read") return
            end
            r.x, r.y, r.z = p.x, p.y, p.z
            local l = nd:call("queryLinkToNodes")
            for i = 0, (l and l:call("getNodeCount") or 0) - 1 do
                local o = l:call("getNode", i)
                if o then
                    local id = o:call("get_ID")
                    r.nb[#r.nb + 1] = id
                    if G.n[id] == nil then G.n[id] = false G.q[#G.q + 1] = o end
                end
            end
            G.n[nd:call("get_ID")] = r G.count = G.count + 1
        end
    end
    if G.qi > #G.q then G.ready, G.q = true, {} P.note("map read: " .. G.count .. " places") end
end
local function blocked(x, y, z)
    for _, b in ipairs(P.blocks) do if math.abs(b.y - y) < 1.5 and (b.x - x) ^ 2 + (b.z - z) ^ 2 < b.r * b.r then return true end end
    return false
end
local function search(G, from, to)
    if not (G.n[from] and G.n[to]) then return nil end
    local T, open, g, came, shut = G.n[to], { { 0, from } }, { [from] = 0 }, {}, {}
    local function push(f, id)          -- (a plain binary heap)
        local i = #open + 1 open[i] = { f, id }
        while i > 1 do local h = i // 2 if open[h][1] <= open[i][1] then break end open[h], open[i] = open[i], open[h] i = h end
    end
    local function pop()
        local r, l = open[1], table.remove(open)
        if #open > 0 then open[1] = l local i = 1
            while true do local a, m = i * 2, i
                if open[a] and open[a][1] < open[m][1] then m = a end
                if open[a + 1] and open[a + 1][1] < open[m][1] then m = a + 1 end
                if m == i then break end open[m], open[i] = open[i], open[m] i = m end end
        return r[2]
    end
    while #open > 0 do
        local id = pop()
        if id == to then break end
        if not shut[id] then
            shut[id] = true
            local a = G.n[id]
            for _, nb in ipairs(a.nb) do
                local b = G.n[nb]
                if b and not shut[nb] then
                    local c = g[id] + math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2)
                    if blocked(b.x, b.y, b.z) or blocked((a.x + b.x) / 2, (a.y + b.y) / 2, (a.z + b.z) / 2) then c = c + 60 end
                    if not g[nb] or c < g[nb] then g[nb], came[nb] = c, id push(c + math.sqrt((T.x - b.x) ^ 2 + (T.y - b.y) ^ 2 + (T.z - b.z) ^ 2), nb) end
                end
            end
        end
    end
    if to ~= from and not came[to] then return nil end
    local out, id = {}, to
    while id do table.insert(out, 1, { x = G.n[id].x, y = G.n[id].y, z = G.n[id].z }) id = came[id] end
    return out, g[to]
end
-- is it free from (x, z) toward a heading for d metres, at shin and chest height
local SYS, ST = sdk.get_native_singleton("via.physics.System"), sdk.find_type_definition("via.physics.System")
if not P.rq then P.rq, P.rr = sdk.create_instance("via.physics.CastRayQuery"):add_ref_permanent(), sdk.create_instance("via.physics.CastRayResult"):add_ref_permanent() end
function P.ray(a, b)
    local q, r = P.rq, P.rr
    q:call("clearOptions") q:call("enableNearSort")
    local fi = q:call("get_FilterInfo") fi:call("set_Layer", 2) fi:call("set_MaskBits", 202) fi:call("set_Group", 1584) q:call("set_FilterInfo", fi)       -- (the player's walking body's own)
    q:call("setRay(via.vec3, via.vec3)", VF(a[1], a[2], a[3]), VF(b[1], b[2], b[3]))
    r:call("clear")
    sdk.call_native_func(SYS, ST, "castRay(via.physics.CastRayQuery, via.physics.CastRayResult)", q, r)
    local n = r:call("get_NumContactPoints") or 0
    if n == 0 then return nil end
    local c = r:call("getContactCollidable(System.UInt32)", 0)
    local go = c and safe(c.call, c, "get_GameObject")
    return r:call("getContactPoint(System.UInt32)", 0):get_field("Position"), go and safe(go.call, go, "get_Name")
end
local function clear(p, yaw, d)
    local sx, sz = math.sin(yaw), math.cos(yaw)
    for _, h in ipairs({ 0.45, 1.1 }) do
        local hit, what = P.ray({ p.x + sx * 0.32, p.y + h, p.z + sz * 0.32 }, { p.x + sx * d, p.y + h, p.z + sz * d })
        if hit then return false, what end
    end
    return true
end
P.clear = clear
-- Our own way over the real ground, for where no enemy walks (no map): a search over a grid of steps, each felt out with rays the first time (the ground under it, nothing solid
-- between), a few ms a frame. Doors count as passable, at a price: they're opened on the way. The nearest it could get when there is no whole way (P.seek.part).
local STEP, UP, DROP = 0.4, 0.5, 1.1
local function ground(x, y, z)
    local hit, what = P.ray({ x, y + 1.3, z }, { x, y - 2.2, z })
    return hit and hit.y, what
end
local function doorish(n) n = tostring(n):lower() return n:find("door") or n:find("gate") end
local function step_cost(ax, ay, az, bx, by, bz)          -- nil: no; or the extra price, and whether only crouched
    local dx, dz = bx - ax, bz - az local l = math.sqrt(dx * dx + dz * dz) local nx, nz = -dz / l * 0.24, dx / l * 0.24
    local extra, low = 0, false
    local function free(h, side)
        local hit, what = P.ray({ ax + nx * side, ay + h, az + nz * side }, { bx + dx * 0.25 + nx * side, by + h, bz + dz * 0.25 + nz * side })
        if hit and doorish(what) then extra = 4 return true end
        return not hit
    end
    if not free(0.5, 0) then return nil end
    if not (free(1.15, 1) and free(1.15, -1) and free(1.6, 0)) then
        if not (free(0.75, 1) and free(0.75, -1)) then return nil end
        low, extra = true, extra + 1.5
    end
    return extra, low
end
local function plan(a, b, near)
    local ox, oz = a.x, a.z
    local S = { a = a, b = b, near = near or 1.0, t = os.clock(), n = 0 }
    local cell, open = {}, {}
    local function h(c) return math.sqrt((c.x - b.x) ^ 2 + (c.z - b.z) ^ 2) + math.abs(c.y - b.y) * 0.8 end
    local function push(f, c) local i = #open + 1 open[i] = { f, c } while i > 1 do local k = i // 2 if open[k][1] <= open[i][1] then break end open[k], open[i] = open[i], open[k] i = k end end
    local function pop() local r, l = open[1], table.remove(open) if #open > 0 then open[1] = l local i = 1 while true do local x, m = i * 2, i
        if open[x] and open[x][1] < open[m][1] then m = x end if open[x + 1] and open[x + 1][1] < open[m][1] then m = x + 1 end if m == i then break end open[m], open[i] = open[i], open[m] i = m end end return r[2] end
    local gy = ground(a.x, a.y, a.z) or a.y
    local first = { i = 0, j = 0, x = a.x, y = gy, z = a.z, g = 0 }
    cell["0:0:" .. math.floor(gy / 1.5 + 0.5)] = first
    push(h(first), first)
    local best, bh = first, h(first)
    S.bn, S.cell = 0, cell
    S.co = coroutine.create(function()
        while #open > 0 and S.n < 14000 do
            local c = pop()
            if not c.shut then
                c.shut = true S.n = S.n + 1
                local hc = h(c)
                if hc < bh - 0.05 then best, bh, S.bn = c, hc, S.n end
                if bh < 3.0 and S.n - S.bn > 900 then S.whole = true break end          -- (as near as it gets: the place is inside or behind something)
                if math.sqrt((c.x - b.x) ^ 2 + (c.z - b.z) ^ 2) < S.near and math.abs(c.y - b.y) < 1.8 then S.whole = true best = c break end
                for di = -1, 1 do for dj = -1, 1 do if di ~= 0 or dj ~= 0 then
                    local x, z = ox + (c.i + di) * STEP, oz + (c.j + dj) * STEP
                    local y = ground(x, c.y, z)
                    if y and y - c.y < UP and c.y - y < DROP then
                        local key = (c.i + di) .. ":" .. (c.j + dj) .. ":" .. math.floor(y / 1.5 + 0.5)
                        local o = cell[key]
                        if not (o and o.shut) then
                            local extra, low = step_cost(c.x, c.y, c.z, x, y, z)
                            if extra then
                                if blocked(x, y, z) then extra = extra + 12 end
                                local g = c.g + STEP * ((di ~= 0 and dj ~= 0) and 1.414 or 1) + extra + math.abs(y - c.y) * 0.5
                                if not o then o = { i = c.i + di, j = c.j + dj, x = x, y = y, z = z, g = 1e9 } cell[key] = o end
                                if g < o.g then o.g, o.from, o.low = g, c, low or nil push(g + h(o) * 1.6, o) end
                            end
                        end
                    end
                end end end
                if S.n % 6 == 0 then coroutine.yield() end
            end
        end
        local pts, c = {}, best
        while c do table.insert(pts, 1, { x = c.x, y = c.y, z = c.z, low = c.low }) c = c.from end
        -- the corners only: a straight free stretch in one go
        local out, i = {}, 1
        while i < #pts do
            local k = i + 1
            for m = math.min(#pts, i + 12), i + 2, -1 do
                local A, B2, fine = pts[i], pts[m], true
                if pts[i + 1].low or B2.low then fine = false end for q = i + 1, m - 1 do if pts[q].low then fine = false end local f = (q - i) / (m - i) if math.abs(A.y + (B2.y - A.y) * f - pts[q].y) > 0.25 then fine = false end end
                if fine then local e, low = step_cost(A.x, A.y, A.z, B2.x, B2.y, B2.z) if e == 0 and not low then k = m break end end
            end
            out[#out + 1] = pts[k] i = k
            coroutine.yield()
        end
        S.pts, S.len, S.left = out, best.g, bh
    end)
    return S
end
function P.seek_step(ms)
    local S = P.seek
    if not S or S.pts or S.fail then return end
    local t0 = os.clock()
    while os.clock() - t0 < ms / 1000 do
        local ok, e = coroutine.resume(S.co)
        if not ok then S.fail = tostring(e) P.note("seek: " .. S.fail) return end
        if S.pts then S.took = os.clock() - S.t P.note(string.format("way felt out: %d steps, %.0f m, %.1f m short, %s in %.1f s", S.n, S.len, S.left, S.whole and "whole" or "part", S.took)) return end
    end
end
-- the way from a to b: { {x,y,z}... }, its length, the map it's on; nil: none. reach: how far from the map either end may be
function P.path(a, b, reach)
    local best, bd, bn
    for _, n in ipairs(maps()) do
        local s = surface(n)
        if s:call("hasValidMap") == true then
            s:call("set_AgentRad", 0.3) s:call("set_NoStartNodeSearch", 1) s:call("set_NoEndNodeSearch", 1)
            s:call("set_StartNodeSearchRange", 2.5) s:call("set_EndNodeSearchRange", (reach or 2.5) + 0.0)
            local rep = sdk.create_instance("via.navigation.PathQueryReport", true)
            local ok = safe(s.call, s, "queryPathSync(via.vec3, via.vec3, via.navigation.PathQueryReport)", VF(a.x, a.y, a.z), VF(b.x, b.y, b.z), rep)
            local pi = ok == true and rep:call("get_PathInfo")
            if pi then
                safe(pi.call, pi, "createTraceLine")
                local pts = {}
                local nn = pi:call("getNodeCount") or 0
                local n0, n1 = nn > 0 and pi:call("getNode", 0), nn > 0 and pi:call("getNode", nn - 1)
                local G = read_graph(n, n0)
                local own = #P.blocks > 0 and G and G.ready and n0 and search(G, n0:call("get_ID"), n1:call("get_ID"))
                if own then pts = own else
                for i = 0, (safe(pi.call, pi, "get_PathPointCount") or 0) - 1 do
                    local q = safe(pi.call, pi, "getPortalPos", i)
                    if q then pts[#pts + 1] = { x = q.x, y = q.y, z = q.z } end
                end end
                pts[#pts + 1] = { x = b.x, y = b.y, z = b.z }
                local d, l = 0, a
                for _, q in ipairs(pts) do d = d + len(l.x, l.y, l.z, q.x, q.y, q.z) l = q end
                if not bd or d < bd then best, bd, bn = pts, d, n end
            end
        end
    end
    return best, bd, bn
end

-- The body and the eyes ----------------------------------------------------------------------------------------
local function upd(go)
    if P.u_go ~= go or not (P.u and coop8_alive(P.u)) then
        P.u_go, P.u = go, nil
        for _, c in ipairs(safe(coop8_elements, go:call("get_Components")) or {}) do
            local n = c:get_type_definition():get_full_name()
            if n:find("%.PlayerUpdater") then P.u, P.fps, P.rose = c, n:find("FPS") ~= nil, n:find("Pl3000") ~= nil end
        end
    end
    return P.u
end
function P.status() return P.u and safe(P.u.call, P.u, "get_playerstatus") end
local function me() local go = B.player() local p = go and safe(function() return go:call("get_Transform"):call("get_Position") end) return p, go end
local function eyes()
    local r = sdk.get_primary_camera():call("get_GameObject"):call("get_Transform"):call("get_Rotation") * VF(0, 0, -1)
    return math.atan(r.x, r.z), math.asin(math.max(-1, math.min(1, r.y))), r
end
P.eyes = eyes
local function wrap(a) while a > math.pi do a = a - 2 * math.pi end while a < -math.pi do a = a + 2 * math.pi end return a end
-- turned toward yaw / pitch at a hand's pace: at most RATE a second, slower as it gets there; true once it's on it
local RATE = 5.0
local function turn(go, yaw, pitch, dt, near)
    local y0, p0 = eyes()
    local dy, dp = wrap(yaw - y0), (pitch or 0) - p0
    local on = math.abs(dy) < (near or 0.05) and math.abs(dp) < (near or 0.05)
    local k = math.min(1, dt * 9)
    local sy, sp = math.max(-RATE * dt, math.min(RATE * dt, dy * k)), math.max(-RATE * dt, math.min(RATE * dt, dp * k))
    local th, ph = y0 + sy, -(p0 + sp)
    local q = Quaternion.new(math.cos(th / 2), 0, math.sin(th / 2), 0) * Quaternion.new(math.cos(ph / 2), math.sin(ph / 2), 0, 0)
    local cam = upd(go):call("get_playerCamera")
    if P.fps or P.rose then if not on then cam:call("setRotation", q) end else cam:call("set_cameraRotation", q) end
    return on, dy
end
P.turn = turn

-- wedged: pushes with all its might in each of eight directions in turn, till it has come half a metre away; P.wr.free: which one did it
function P.wriggle() local p = me() P.wr = { x = p.x, z = p.z, t = os.clock(), base = (eyes()) } P.note(string.format("wedged at %.2f,%.2f: wriggles", p.x, p.z)) return "wriggles" end
local function wriggle(now, dt, p, go)
    local W = P.wr
    if not W or W.over then return false end
    local k = math.floor((now - W.t) / 1.1)
    if (p.x - W.x) ^ 2 + (p.z - W.z) ^ 2 > 0.25 then W.over, W.free = true, k P.note("free, pushing direction " .. k) elseif k >= 8 then W.over = true P.note("wedged: no direction frees") end
    if W.over then P.lx, P.ly, P.way = 0, 0, nil return false end
    turn(go, W.base + k * math.pi / 4, 0, dt * 3) P.lx, P.ly = 0, (now - W.t) % 1.1 > 0.35 and 1 or 0
    return true
end
-- Walking ------------------------------------------------------------------------------------------------------
function P.go(x, y, z, r) P.to = { x = x, y = y, z = z, r = r or 1.2, t = os.clock() } P.way, P.res, P.seek, P.stuck_n = nil, nil, nil, 0 P.best, P.best_t = nil, os.clock() P.on = true return "going" end
function P.stop() P.to, P.way, P.seek, P.after = nil, nil, nil, nil P.lx, P.ly = 0, 0 return "stopped" end
function P.halt() P.to, P.way, P.seek = nil, nil, nil P.lx, P.ly = 0, 0 end
local function done(why) P.res = why P.note(why) P.to, P.way = nil, nil P.lx, P.ly = 0, 0 end
local function walk(now, dt, p, go)
    local T = P.to
    if not T then return end
    local d = math.sqrt((T.x - p.x) ^ 2 + (T.z - p.z) ^ 2)
    if d < T.r and math.abs(T.y - p.y) < 2.2 then return done("there") end
    if P.seek and P.seek.pts and P.seek.to == T then
        P.way, P.wi, P.way_t, P.way_d, P.way_n = P.seek.pts, 1, now + (P.seek.whole and 60 or 12), P.seek.len, "felt"
        if #P.way == 0 then P.way = { { x = T.x, y = T.y, z = T.z } } end
        P.no_way = P.seek.whole and 0 or (P.no_way or 0) + 1
        P.felt, P.seek = P.seek, nil
    end
    if P.seek and P.seek.fail then P.seek = nil end
    if not P.way or now - P.way_t > 2.5 then
        if P.seek then P.lx, P.ly = 0, 0 P.at_t = now return end                -- (looking which way to go)
        local w, wd, wn
        if P.stuck_n < 2 then w, wd, wn = P.path(p, T, T.reach) end
        P.way, P.way_t, P.way_d, P.way_n, P.wi = w, now, wd, wn, 1
        if not w then P.seek = plan(p, T, T.r) P.seek.to = T P.lx, P.ly = 0, 0 P.at_t = now return end
        P.no_way = 0
    end
    local w = P.way
    -- the point a good step ahead: past those already behind us
    while P.wi < #w and math.sqrt((w[P.wi].x - p.x) ^ 2 + (w[P.wi].z - p.z) ^ 2) < 0.55 do P.wi = P.wi + 1 end
    local g = w[P.wi]
    if P.way_n == "felt" and P.wi == #w and math.sqrt((g.x - p.x) ^ 2 + (g.z - p.z) ^ 2) < 0.6 then
        P.parts = (P.parts or 0) + 1 T.parts = (T.parts or 0) + 1 P.way = nil
        if P.felt and not P.felt.whole and P.try_reach(T) then return end            -- (no way on: whatever can be opened or used from here)
        if T.parts > 6 then return done(string.format("no way on from %.1f,%.1f,%.1f", p.x, p.y, p.z)) end
        return
    end
    if P.best == nil or P.way_d and P.way_d < P.best - 0.5 then P.best, P.best_t = P.way_d, now end
    -- not getting on: a step aside, then the other way, then given up
    if P.at_t == nil or now - P.at_t > 1.0 then
        local moved = P.at and math.sqrt((P.at.x - p.x) ^ 2 + (P.at.z - p.z) ^ 2) or 1
        P.at, P.at_t = { x = p.x, y = p.y, z = p.z }, now
        P.still = moved < 0.25 and (P.still or 0) + 1 or 0
        if P.still == 1 then
            for _, t in ipairs(P.things(2.6, true)) do
                if not (P.opened and P.opened[t.key] and now - P.opened[t.key] < 20) and not t.name:find("ypewriter") then
                    P.opened = P.opened or {} P.opened[t.key] = now local to = P.to P.use(t) P.after = to P.note("in the way: " .. t.name) return end
            end
        end
        if P.still >= 2 then P.side_t, P.side, P.still = now + 0.7, (P.side or -1) * -1, 0 P.stuck_n = P.stuck_n + 1 P.press("A") if P.way_n ~= "felt" or P.stuck_n % 2 == 0 then P.way = nil end
            if g then P.blocks[#P.blocks + 1] = { x = p.x + math.sin(P.head or 0) * 0.5, y = p.y, z = p.z + math.cos(P.head or 0) * 0.5, r = 0.45 } end end
        if P.stuck_n == 5 or P.stuck_n == 10 then P.stuck_n = P.stuck_n + 1 P.wriggle() return end
        if P.stuck_n >= 14 then return done(string.format("stuck %.1f,%.1f,%.1f", p.x, p.y, p.z)) end
    end
    if not g or P.way == nil then return end
    local yaw = math.atan(g.x - p.x, g.z - p.z)
    -- something in the way: the nearest heading that's free
    if d > 1.0 and not (g.low or w[P.wi + 1] and w[P.wi + 1].low) then
        for _, k in ipairs({ 0, 0.4, -0.4, 0.8, -0.8, 1.25, -1.25 }) do
            if clear(p, yaw + k * (P.side or 1), 0.95) then yaw = yaw + k * (P.side or 1) break end
        end
    end
    -- under something low: crouched from a step before it to a step after
    local low = g.low or w[P.wi + 1] and w[P.wi + 1].low and math.sqrt((g.x - p.x) ^ 2 + (g.z - p.z) ^ 2) < 1.2 or P.wi > 1 and w[P.wi - 1].low
    local st = P.status and P.status()
    local down = st and safe(st.call, st, "get_isCrouch") == true
    if st and (low and true or false) ~= down and now - (P.crouch_t or 0) > 1.0 then P.crouch_t = now P.press("R3", 0.12) end
    P.head = yaw
    local _, dy = turn(go, yaw, 0, dt)
    local rel = wrap(yaw - (eyes()))
    local push = math.abs(rel) > 1.2 and 0 or 1
    P.lx, P.ly = -math.sin(rel) * push, math.cos(rel) * push
    if P.side_t and now < P.side_t then P.lx, P.ly = P.side, -0.4 end
    if d > 6 and push == 1 and not low and T.run ~= false and now - (P.run_t or 0) > 1.0 then P.run_t = now P.press("L3", 0.12) end
end
-- Things to use: everything the game holds ready for a prompt (InteractManager.InteractObjList) ------------------
local function im() return sdk.get_managed_singleton("app.InteractManager") end
local function name_of(go)
    local t = go:call("get_Transform") local n = {}
    for _ = 1, 3 do if not t then break end n[#n + 1] = tostring(t:call("get_GameObject"):call("get_Name")) t = t:call("get_Parent") end
    return table.concat(n, "<")
end
P.used = P.used or {}
-- { obj, x,y,z, d, name, kind } within r metres, the nearest first; all = those already used too
function P.things(r, all)
    local p, out = me(), {}
    local m = im() local l = m and m:get_field("InteractObjList")
    for i = 0, (l and l:call("get_Count") or 0) - 1 do
        pcall(function()
            local o = l:call("get_Item", i)
            if not o or o:call("get_enable") ~= true then return end
            local go = o:call("get_parentObject")
            local nm = go:call("get_Name")
            local door = nm == "InteractFront" or nm == "InteractBehind"          -- (doors open as they're walked into: only used when in the way)
            if door and not all or not door and (o:call("get_interactIconDisp") ~= true or go:call("get_Update") ~= true) then return end
            local q = go:call("get_Transform"):call("get_Position")
            local d = len(p.x, p.y, p.z, q.x, q.y, q.z)
            if d > (r or 15) or q.y < -400 then return end
            local key = string.format("%s@%.0f,%.0f,%.0f", go:call("get_Name"), q.x * 2, q.y * 2, q.z * 2)
            if not all and P.used[key] and P.used[key] >= 2 then return end
            out[#out + 1] = { obj = o, go = go, x = q.x, y = q.y, z = q.z, d = d, key = key, name = name_of(go), kind = go:call("getComponent(System.Type)", sdk.typeof("app.InteractHold")) and "Hold" or o:get_type_definition():get_name(), door = door }
        end)
    end
    table.sort(out, function(a, b) return a.d < b.d end)
    return out
end
function P.prompt()          -- what the prompt on the screen is for
    local m = im() local o = m and m:get_field("PrevNearestInteract")
    return o
end
function P.use(t) P.using, P.last_used = t, t t.t = os.clock() t.tries = 0 P.used[t.key] = (P.used[t.key] or 0) + 1 P.on = true return P.go(t.x, t.y, t.z, 1.0) end
-- what can be used from the ground last felt out, not yet tried on this errand, the nearest to where we're going first
function P.can_reach(t)
    local F = P.felt
    if not F then return false end
    for _, c in pairs(F.cell) do if c.shut and (c.x - t.x) ^ 2 + (c.z - t.z) ^ 2 < 1.7 and t.y - c.y < 2.3 and t.y - c.y > -0.5 then return true end end
    return false
end
function P.try_reach(T)
    T.tried = T.tried or {}
    local best, bd
    for _, t in ipairs(P.things(40, true)) do
        if not T.tried[t.key] and not t.name:find("ypewriter") and not t.name:find("Duke") and P.can_reach(t) then
            local d = len(t.x, t.y, t.z, T.x, T.y, T.z)
            if not bd or d < bd then best, bd = t, d end
        end
    end
    if not best then return false end
    T.tried[best.key] = true T.parts = 0
    P.note("no way on: tries " .. best.name)
    P.use(best) P.after = T
    return true
end
local function use(now, dt, p, go)
    local t = P.using
    if not t then return false end
    if now - (P.live_t or 0) < 0.2 and P.live_of == t then else
        P.live_t, P.live_of, P.live = now, t, false
        for _, x in ipairs(P.things(60, true)) do if x.obj:get_address() == t.obj:get_address() then P.live = true break end end
    end
    local ok, live = true, P.live
    if P.menu() then t.gone = nil return true end
    if live then t.gone = nil else t.gone = t.gone or now end
    if not live and now - t.gone < 0.7 then return true end
    if not ok or not live then P.note("used " .. t.name) P.using, P.did = nil, "used" P.halt() return true end
    local d = math.sqrt((t.x - p.x) ^ 2 + (t.z - p.z) ^ 2)
    if now - t.t > 25 + 6 * (t.opens or 0) then local q = P.prompt() local qn = q and safe(function() return name_of(q:call("get_parentObject")) end) local ya, pi = eyes()
        P.note("couldn't use " .. t.name .. string.format(" from %.1f m, prompt %s, eyes %.0f/%.0f, wanted %.0f, pressed %d", d, tostring(qn), math.deg(ya), math.deg(pi), math.deg(math.atan(t.x - p.x, t.z - p.z)), t.tries)) P.using, P.did = nil, "couldn't" P.halt() return true end
    -- near: look at it and press once the prompt is its own
    local pr = P.prompt()
    local mine = pr and pr:get_address() == t.obj:get_address()
    if P.to and not mine and (d > 0.9 or t.sides) then return false end      -- (still walking there)
    -- (there, no prompt: a button on a wall shows it from its front only; another side is tried, a few times)
    if mine or P.menu() then t.wait = nil else t.wait = t.wait or now end
    if t.wait and now - t.wait > 2.0 and #(t.sides or {}) < 6 then
        t.sides = t.sides or {} t.sides[#t.sides + 1] = { x = p.x, z = p.z } t.wait = nil
        local s = P.spot(t, t.sides)
        if s then t.t = now P.note(string.format("no prompt here, tries from %.1f,%.1f", s.x, s.z)) P.go(s.x, s.y, s.z, 0.3) return false end
    end
    local yaw, pitch = math.atan(t.x - p.x, t.z - p.z), math.atan((t.y + 0.05) - (p.y + 1.5), math.max(0.25, d))
    local on = turn(go, yaw, math.max(-1.2, math.min(1.0, pitch)), dt, 0.06)
    P.lx, P.ly = 0, (d > 1.0 and not mine and clear(p, yaw, 0.7)) and 0.45 or 0
    -- (something else lies before it, its prompt covers this one's: taken first, as anybody would)
    if pr and not mine and d < 1.8 and now - t.t > 4 and now - (P.used_t or 0) > 1.5 then
        local q = safe(function() return pr:call("get_parentObject"):call("get_Transform"):call("get_Position") end)
        if q and len(q.x, q.y, q.z, t.x, t.y, t.z) < 0.8 then P.used_t = now t.t = now - 3 P.press("A", 0.12) P.note("takes what's before it") end
    end
    if mine and now - (t.press or 0) > 1.2 then t.press = now P.used_t = now t.tries = t.tries + 1 P.press("A", t.kind:find("Hold") and 2.2 or 0.12) P.to = nil end
    if t.tries > ((t.opens or 0) > 0 and 9 or 4) and now - t.press > 1.5 then P.note("pressed, nothing: " .. t.name) P.using, P.did = nil, "pressed" P.halt() end
    return true
end

-- Fighting -----------------------------------------------------------------------------------------------------
local function health()
    local dc = B.damage_controller() local mx = dc and dc:call("get_maxHealth")
    return mx and mx > 0 and dc:call("get_health") / mx or 1
end
P.health = health
P.fight = P.fight ~= false
local HANDGUN = 1179972000
local function foe(p)
    local best, bd
    for id, e in pairs(coop8_enemies and coop8_enemies.tracked or {}) do
        local n = id:match("(em%d%d%d%d)") or ""
        if not e.dead and (e.hp or 1) > 0 and not n:match("^em30") and not n:match("^em4") and n ~= "em1380" then
            pcall(function()
                if not (e.go:call("get_DrawSelf") and not e.dc:call("get_isDead")) then return end
                local q = e.go:call("get_Transform"):call("get_Position")
                local d = len(p.x, p.y, p.z, q.x, q.y, q.z)
                if d > 16 or bd and d >= bd then return end
                -- seen: nothing solid between the eyes and its chest
                local hit = P.ray({ p.x, p.y + 1.5, p.z }, { q.x, q.y + 1.1, q.z })
                if hit and len(hit.x, hit.y, hit.z, q.x, q.y + 1.1, q.z) > 1.3 then return end
                best, bd = { e = e, x = q.x, y = q.y, z = q.z, id = id }, d
            end)
        end
    end
    return best, bd
end
local function fight(now, dt, p, go)
    if not P.fight then return false end
    if now - (P.foe_t or 0) > 0.15 then P.foe_t = now P.foe, P.foe_d = foe(p) if P.foe then P.seen_t = now end end
    if health() < 0.45 and now - (P.heal_t or 0) > 4 then P.heal_t = now P.press("RB", 0.15) P.note("heals") end
    local f = P.foe
    if not f then P.aim_t = nil return false end
    local q = f.e.go:call("get_Transform"):call("get_Position")
    local dx, dz = q.x - p.x, q.z - p.z
    local d = math.sqrt(dx * dx + dz * dz)
    local u = upd(go)
    local gun = safe(u.call, u, "get_playerGun")
    local held = gun and safe(gun.call, gun, "get_equipWeaponObject")
    local is_gun = held and held:get_type_definition():get_name() == "WeaponGunCore"
    if now - (P.house_t or 0) > 5 then            -- (rounds and a gun in hand, as a player who has looked around has)
        P.house_t = now
        pcall(function()
            local inv = sdk.get_managed_singleton("app.InventoryManager"):call("get_activeInventory")
            if (inv:call("getTotalStackSize", HANDGUN, false, false) or 0) < 20 then coop8_bag_jobs = coop8_bag_jobs or {} P.short = (P.short or 0) + 1 sdk.get_managed_singleton("app.InventoryManager"):call("createAndAddItem", HANDGUN, 40, 0, 0) end
            if not is_gun then
                local items = inv:call("get_items")
                for i = 0, items:call("get_Count") - 1 do local it = items:call("get_Item", i)
                    if it:get_type_definition():get_name() == "WeaponGunCore" then u:call("get_playerWeaponChange"):call("requestUseItem", it, false, false) break end end
            end
        end)
    end
    local on = turn(go, math.atan(dx, dz), math.atan(q.y + 1.15 - (p.y + 1.55), math.max(0.3, d)), dt, 0.07)
    P.lx, P.ly = 0, 0
    if is_gun then
        if d < 1.6 then P.press("LB", 0.3) P.ly = -1.0                  -- too near: guard and back off
        else
            P.press("LT", 0.25) P.aim_t = P.aim_t or now
            if d < 4 then P.ly = -0.8 end
            if gun:call("get_isGunShootEmpty") == true then if now - (P.rel_t or 0) > 2.5 then P.rel_t = now P.press("X", 0.15) end
            elseif on and now - P.aim_t > 0.4 and now - (P.fire_t or 0) > 0.45 then P.fire_t = now P.fired = (P.fired or 0) + 1 P.press("RT", 0.1) end
        end
    else
        if d > 1.7 then P.lx, P.ly = 0, 1 elseif now - (P.fire_t or 0) > 0.6 then P.fire_t = now P.press("RT", 0.12) end
    end
    return true
end

-- What to do next, by itself -------------------------------------------------------------------------------------
--   PB.mode = "lead" (to PB.aim {x,y,z,r}, looking at what lies on the way)   "with" (stays with the friend, looks around near them)   nil (only what it's told)
local SKIP = { "ypewriter", "avePoint", "Duke", "Merchant", "Shop" }       -- (never a save; the shop is each player's own)
local function wanted(t)
    for _, w in ipairs(SKIP) do if t.name:find(w, 1, true) then return false end end
    return true
end
local function friend()
    local s = coop8_friend_pos and coop8_friend_pos(os.clock())
    return s and { x = s.px, y = s.py, z = s.pz }
end
local function reading() local m = im() return m and safe(m.call, m, "NowDetailSearch") == true end
local function menu()          -- the bag or the shop is open
    local gm = sdk.get_managed_singleton("app.GUIManager")
    return gm and (safe(gm.call, gm, "isShowingGUIInventory") == true or safe(gm.call, gm, "isShowingGUIShop") == true or safe(gm.call, gm, "isExclusiveMode") == true)   -- (exclusive: "Select an item to use")
end
P.menu = menu
local function brain(now, p, go)
    if menu() then
        if not P.menu_t then
            P.menu_t, P.pick = now, nil
            if now - (P.used_t or -9) < 5 then local t = P.using or P.last_used or P P.pick, P.pick_at = 0, t.opens or 0 t.opens = P.pick_at + 1 end
        end
        -- (opened by what was just pressed: "Select an item to use": a wrong one closes the screen, so the next one down is tried the next time)
        if P.pick and P.pick <= P.pick_at then
            if now - P.menu_t > 1.5 and now - (P.pick_t or 0) > 0.5 then P.pick_t = now
                if P.pick < P.pick_at then P.press("DOWN", 0.12) else P.press("OK", 0.12) P.press("A", 0.12) end
                P.pick = P.pick + 1
            end
            return true
        elseif P.pick and now - (P.pick_t or 0) < 3 then return true end
        if now - P.menu_t > 1.5 and now - (P.back_t or 0) > 1.0 then P.back_t = now P.press("B", 0.12) end
        return true
    end
    P.menu_t = nil
    if reading() then            -- (a note or an item held up to look at: read, then put away)
        P.read_t = P.read_t or now
        if now - P.read_t > 1.2 and now - (P.back_t or 0) > 0.8 then P.back_t = now P.press("B", 0.12) end
        return true
    end
    P.read_t = nil
    if not P.mode or P.using then return false end
    local f = friend()
    local fd = f and len(p.x, p.y, p.z, f.x, f.y, f.z)
    -- a friend who's down comes first
    local fdown = coop8_enemies and coop8_enemies.friend_down_t and coop8_enemies_friend_down and coop8_enemies_friend_down(coop8_enemies.friend_down_t, now)
    if fdown and f and fd < 60 then
        if fd > 1.8 and (not P.to or P.to.why ~= "revive" or now - P.to.t > 3) then P.go(f.x, f.y, f.z, 1.2) P.to.why = "revive" P.revs = (P.revs or 0) + (P.rev_on and 0 or 1) P.rev_on = true end
        return false
    end
    P.rev_on = nil
    if P.mode == "with" and f and fd > 9 and (not P.to or P.to.why ~= "friend" or now - P.to.t > 2.5) then P.go(f.x, f.y, f.z, 3.0) P.to.why = "friend" return false end
    if P.mode == "with" and P.to and P.to.why == "friend" then return false end
    -- look around: the nearest thing not yet used
    if now - (P.look_t or 0) > 1.0 and P.explore ~= false then
        P.look_t = now
        for _, t in ipairs(P.things(P.reach or (P.mode == "with" and 8 or 10))) do
            if wanted(t) and math.abs(t.y - p.y) < 2.6 and (not (P.mode == "with" and f) or len(t.x, t.y, t.z, f.x, f.y, f.z) < 11) then
                local w, d = P.path(p, t, 2.5)
                if (w and d < 22) or t.d < 2.5 or P.can_reach(t) then local to = P.to P.use(t) P.after = to and to.why == "aim" and to or nil return false end
                if #maps() > 0 and w then P.used[t.key] = (P.used[t.key] or 0) + 1 end
            end
        end
    end
    if P.mode == "lead" and P.aim and not P.after and (not P.to or P.to.why ~= "aim") and now - (P.again_t or 0) > 2 then P.again_t = now
        P.go(P.aim.x, P.aim.y, P.aim.z, P.aim.r or 0.6) P.to.why = "aim"
        P.aims = (P.aims or 0) + 1
    end
    return false
end
function P.tick()
    local now = os.clock()
    local dt = math.min(0.1, now - (P.t or now)) P.t = now
    local p, go = me()
    if not p or P.pause then P.lx, P.ly = 0, 0 return end
    for _, G in pairs(P.graphs) do if not G.ready then grow(G, 3) break end end
    if P.after and not P.using then P.to, P.after, P.way, P.still = P.after, nil, nil, 0 P.to.t = now end
    if P.to and now - (P.floor_t or 0) > 0.5 then
        P.floor_t = now
        P.nofloor = P.ray({ p.x, p.y + 0.5, p.z }, { p.x, p.y - 3.0, p.z }) and 0 or (P.nofloor or 0) + 1
        if P.nofloor >= 4 then P.nofloor, P.using, P.after = 0, nil, nil P.did = P.did or "couldn't" P.halt() P.res = "no way: no ground here" P.note(P.res) return end
    end
    -- P.gaze = function() -> a place to keep one's eyes on (true as second: the other way), or nil (tests)
    if P.gaze then local q, away = P.gaze() if q then turn(go, math.atan(q.x - p.x, q.z - p.z) + (away and math.pi or 0), away and 0 or math.atan((q.y + 1.2) - (p.y + 1.5), len(p.x, 0, p.z, q.x, 0, q.z)), dt) P.state = "gaze" return end end
    P.seek_step(5)
    if coop8_event_running and coop8_event_running(now) then P.lx, P.ly = 0, 0 P.state = "scene" return end
    if coop8_revive and coop8_revive.downed then P.lx, P.ly = 0, 0 P.state = "down" return end
    if fight(now, dt, p, go) then P.state = "fight" P.way = nil P.at_t = now return end
    if brain(now, p, go) then P.lx, P.ly = 0, 0 P.state = "read" return end
    if wriggle(now, dt, p, go) then P.state = "wriggle" P.at_t = now return end
    if use(now, dt, p, go) then P.state = "use" return end
    walk(now, dt, p, go)
    P.state = P.to and "walk" or "idle"
end
-- where one could stand to use thing t: ground, room to stand, nothing solid between the eyes and it; the nearest to 1.1 m from it
function P.spot(t, not_here)      -- (not_here: places tried already)
    local best, bd
    for _, r in ipairs({ 1.0, 1.3, 0.75, 1.6 }) do
        for k = 0, 15 do
            local a = k * math.pi / 8 local x, z = t.x + math.sin(a) * r, t.z + math.cos(a) * r
            for _, top in ipairs({ 0.3, 1.2 }) do
                local g = P.ray({ x, t.y + top, z }, { x, t.y - 2.3, z })
                local tried = false
                for _, n in ipairs(not_here or {}) do if (n.x - x) ^ 2 + (n.z - z) ^ 2 < 0.36 then tried = true end end
                if g and not tried and not blocked(x, g.y, z) then
                    local s = { x = x, y = g.y, z = z } local room = true
                    for q = 0, 5 do if not clear(s, q * math.pi / 3, 0.42) then room = false break end end
                    if room and not P.ray({ x, g.y + 1.0, z }, { x, g.y + 1.65, z }) then
                        local hit = P.ray({ x, g.y + 1.55, z }, { t.x, t.y, t.z })
                        local gap = hit and len(hit.x, hit.y, hit.z, t.x, t.y, t.z) or 0
                        if gap < 0.45 then local c = math.abs(r - 1.1) + gap if not bd or c < bd then best, bd = s, c end end
                    end
                end
            end
        end
        if best and bd < 0.4 then break end
    end
    return best
end
function P.say()
    local p = me()
    local y = eyes()
    return string.format("%s res=%s at %.1f,%.1f,%.1f yaw %.0f way %s/%s %.1fm %s stuck=%d blocks=%d hp=%.2f fired=%d did=%s using=%s err=%s", tostring(P.state), tostring(P.res), p.x, p.y, p.z, math.deg(y), tostring(P.wi), P.way and #P.way or "-", P.way_d or -1, tostring(P.way_n), P.stuck_n or 0, #P.blocks, health(), P.fired or 0, tostring(P.did), P.using and P.using.name or "-", tostring(P.err))
end
return "player bot " .. GEN .. " A=" .. P.BIT.A .. " OK=" .. P.BIT.OK .. " maps " .. table.concat(maps(), ",")
