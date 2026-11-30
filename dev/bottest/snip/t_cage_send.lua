-- t_cage_send.lua (dev test): a hanging item cage that breaks in this game is sent to the friend, once.
-- A cage (pooled sm83_207) hangs at a cage spot (app.Spawn.PropsSpawnInfo "PropsSpawnInfo_ItemBoxHangingCage_<n>");
-- when it breaks, the game brings out the spot's supply and sets the spot's PastSpawnItem (bots A / B, 2026-11-30). The
-- test hits the nearest live, whole cage the way a shot does (the game's own manual damage from the player:
-- PropsDamageController.addManualDamage; the cage falls, breaks and drops its supply) and wants
-- "cage <chapter>/<folder>/<spot>" sent exactly once within 3 s: the chapter folder in the spot's folder path
-- ("Chapter2_1" in Chapter/Chapter2_1/... and in DLCRoot_GE/.../ChapterTPS/Chapter2_1/...), the folder's name, the spot's
-- name (review 2026-11-30: a later chapter's copy of the village can reuse folder and spot names).
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
local function cage_id(go)
    local f = go:call("get_Folder")
    local chap = ""
    for seg in (f:call("get_Path") or ""):gmatch("[^/]+") do if seg:match("^Chapter%d") then chap = seg .. "/" end end
    return chap .. f:call("get_Name") .. "/" .. go:call("get_Name")
end
local me = B.player():call("get_Transform"):call("get_Position")
local best, bd
for _, s in ipairs(B.find_all("app.Spawn.PropsSpawnInfo") or {}) do
    local go = s:call("get_GameObject")
    local name = go:call("get_Name")
    if name:find("HangingCage") and safe(s.get_field, s, "PastSpawnItem") == false then
        local inst = safe(s.call, s, "get_spawnInstance")
        if inst and safe(inst.call, inst, "get_UpdateSelf") then
            local p = go:call("get_Transform"):call("get_Position")
            local d = (p.x - me.x) ^ 2 + (p.z - me.z) ^ 2
            if not bd or d < bd then best, bd = { s = s, inst = inst, id = cage_id(go) }, d end
        end
    end
end
if not best then return "SKIP setup: no live, whole cage near the bot" end
local ME = { t0 = os.clock(), sent = {} }
TCS = ME
local orig = coop8_send_event
coop8_send_event = function(t) if type(t) == "string" and t:find("^cage ") then ME.sent[#ME.sent + 1] = t end return orig(t) end
local up = best.inst:call("getComponent(System.Type)", sdk.typeof("app.PropsUpdater"))
local dc = up and safe(up.get_field, up, "MyPropsDamageController")
local ok = dc ~= nil and pcall(dc.call, dc, "addManualDamage(via.GameObject, System.Single)", B.player(), 10000.0)
re.on_frame(function()
    if TCS ~= ME or ME.result then return end
    if os.clock() - ME.t0 < 3.0 then return end
    if coop8_send_event ~= orig then coop8_send_event = orig end
    local broken = safe(best.s.get_field, best.s, "PastSpawnItem")
    local want = "cage " .. best.id
    local n = 0
    for _, t in ipairs(ME.sent) do if t == want then n = n + 1 end end
    ME.result = ((ok and broken == true and n == 1 and #ME.sent == 1) and "PASS" or "FAIL") ..
        string.format(" %s: broken here (hit ok=%s, PastSpawnItem=%s), sent %d time(s), %d cage message(s) in all (want true, true, 1, 1)",
            best.id, tostring(ok), tostring(broken), n, #ME.sent)
end)
return "running 3 s: break " .. best.id
