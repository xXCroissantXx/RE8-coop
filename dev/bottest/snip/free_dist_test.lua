-- free_dist_test.lua (dev only): checks coop8_enemies' pool clean-up keeps a near enemy and puts back a far one.
-- FDT_STEP = 1: picks the nearest awake lycan (< 30 m) and the farthest (> 30 m) of the player, marks both as finished
--               in the friend's game and makes a request "wait" (a key in E.spawn_retry no spawn point has).
-- FDT_STEP = 2: reports what happened to both. FDT_STEP = 3: reports and undoes the test marks.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local E = coop8_enemies
local function pos(go) local t = go and safe(go.call, go, "get_Transform") return t and safe(t.call, t, "get_Position") end
local function d(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2) end
local me = pos(B.player())
if not me then return "no player position" end
if FDT_STEP == 1 then
    local near, far
    for id, e in pairs(E.tracked) do
        local p = pos(e.go)
        local awake = safe(e.go.call, e.go, "get_UpdateSelf") == true and safe(e.go.call, e.go, "get_DrawSelf") == true
        if id:find("em1240") and p and p.y > -90 and awake and not e.dead and not E.puppets[id] then
            local dd = d(p, me)
            if dd < 30 and (not near or dd < near.d) then near = { id = id, d = dd } end
            if dd > 30 and (not far or dd > far.d) then far = { id = id, d = dd } end
        end
    end
    FDT = { near = near, far = far, event = coop8_event_running(os.clock()) }
    if not near then return "no lycan nearer than 30 m" end
    E.friend_done[near.id] = true
    if far then E.friend_done[far.id] = true end
    E.spawn_retry["__fdt_wait"] = { n = 0, t = os.clock() + 1e6 }
    return string.format("near %s %.1f m, far %s; scene running=%s; marked, waiting", near.id, near.d, far and string.format("%s %.1f m", far.id, far.d) or "none", tostring(FDT.event))
else
    local o = {}
    for _, k in ipairs({ "near", "far" }) do
        if not FDT[k] then goto continue end
        local id = FDT[k].id
        local e = E.tracked[id]
        local l = E.live[id]
        o[#o + 1] = string.format("%s %s: awake=%s spawned=%s", k, id,
            tostring(e and safe(e.go.call, e.go, "get_UpdateSelf") == true and safe(e.go.call, e.go, "get_DrawSelf") == true),
            tostring(l and safe(l.info.call, l.info, "get_isSpawned")))
        if FDT_STEP == 3 then E.friend_done[id] = nil end
        ::continue::
    end
    if FDT_STEP == 3 then E.spawn_retry["__fdt_wait"] = nil end
    return table.concat(o, "\n")
end
