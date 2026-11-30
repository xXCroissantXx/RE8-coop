-- t_cage_pending.lua (dev test): the friend's break of a cage that isn't live here waits, and lands once it is.
-- CP_ID = "<chapter>/<folder>/<spot>": a whole cage spot whose cage is NOT live here now (far from the bot);
-- CP_NEAR = {x, y, z}: a place near it. Runs the handlers with "cage CP_ID": 1 s later the cage must still be whole and
-- waiting (coop8_gimmicks.cage_pending); then the bot is moved to CP_NEAR and within 15 s the spot's PastSpawnItem
-- must be true.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
local function cage_id(go)
    local f = go:call("get_Folder")
    local chap = ""
    for seg in (f:call("get_Path") or ""):gmatch("[^/]+") do if seg:match("^Chapter%d") then chap = seg .. "/" end end
    return chap .. f:call("get_Name") .. "/" .. go:call("get_Name")
end
if not (CP_ID and CP_NEAR) then return "SKIP setup: CP_ID / CP_NEAR not set" end
local spot
for _, s in ipairs(B.find_all("app.Spawn.PropsSpawnInfo") or {}) do
    local go = s:call("get_GameObject")
    if go:call("get_Name"):find("HangingCage", 1, true) and cage_id(go) == CP_ID then spot = s end
end
if not spot then return "SKIP setup: no spot " .. CP_ID .. " in this scene" end
if safe(spot.get_field, spot, "PastSpawnItem") ~= false then return "SKIP setup: " .. CP_ID .. " is already broken" end
local inst = safe(spot.call, spot, "get_spawnInstance")
if inst and safe(inst.call, inst, "get_UpdateSelf") then return "SKIP setup: the cage at " .. CP_ID .. " is live (the bot is too near)" end
local ME = { t0 = os.clock(), phase = "wait" }
TCP = ME
for _, h in ipairs(coop8_event_handlers) do pcall(h, "cage " .. CP_ID) end
re.on_frame(function()
    if TCP ~= ME or ME.result then return end
    local now = os.clock()
    local broken = safe(spot.get_field, spot, "PastSpawnItem")
    if ME.phase == "wait" and now - ME.t0 >= 1.0 then
        local pend = coop8_gimmicks and coop8_gimmicks.cage_pending and coop8_gimmicks.cage_pending[CP_ID]
        if broken ~= false or not pend then
            ME.result = string.format("FAIL %s: before the bot came near, PastSpawnItem=%s, waiting=%s (want false, true)", CP_ID, tostring(broken), tostring(pend ~= nil))
            return
        end
        ME.phase, ME.t1 = "near", now
        pcall(B.warp, CP_NEAR[1], CP_NEAR[2], CP_NEAR[3])
    elseif ME.phase == "near" then
        local pend = coop8_gimmicks and coop8_gimmicks.cage_pending and coop8_gimmicks.cage_pending[CP_ID]
        if broken == true then
            ME.result = string.format("PASS %s: waited while the cage wasn't live, broken %.1f s after the bot came near (still waiting=%s)", CP_ID, now - ME.t1, tostring(pend ~= nil))
        elseif now - ME.t1 > 15 then
            local i2 = safe(spot.call, spot, "get_spawnInstance")
            ME.result = string.format("FAIL %s: 15 s after the bot came near, PastSpawnItem=%s, cage live=%s, waiting=%s (want true)", CP_ID, tostring(broken),
                tostring(i2 and safe(i2.call, i2, "get_UpdateSelf")), tostring(pend ~= nil))
        end
    end
end)
return "running up to 16 s: the friend's break of " .. CP_ID .. " while it isn't live here"
