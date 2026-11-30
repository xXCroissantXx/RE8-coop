-- t_cage_recv.lua (dev test): the friend's "cage <id>" breaks that cage here the way the game does, and nothing is
-- sent back. Takes the nearest live, whole cage (CR_ID = "<chapter>/<folder>/<spot>": that one), runs the event handlers
-- with "cage <id>" and after 3 s wants: the spot's PastSpawnItem true and its supply out (the game's own break ran), no
-- cage message sent back to the friend, and nothing left of the friend's break here (no waiting entry, no "the friend's"
-- mark: review 2026-11-30, a mark kept for the session would hide a later break of a new copy of that cage).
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
        local id = cage_id(go)
        local inst = safe(s.call, s, "get_spawnInstance")
        if (CR_ID == nil or CR_ID == id) and inst and safe(inst.call, inst, "get_UpdateSelf") then
            local p = go:call("get_Transform"):call("get_Position")
            local d = (p.x - me.x) ^ 2 + (p.z - me.z) ^ 2
            if not bd or d < bd then best, bd = { s = s, id = id }, d end
        end
    end
end
if not best then return "SKIP setup: no live, whole cage" .. (CR_ID and (" " .. CR_ID) or "") .. " near the bot" end
local ME = { t0 = os.clock(), sent = {} }
TCR = ME
local orig = coop8_send_event
coop8_send_event = function(t) if type(t) == "string" and t:find("^cage ") then ME.sent[#ME.sent + 1] = t end return orig(t) end
for _, h in ipairs(coop8_event_handlers) do pcall(h, "cage " .. best.id) end
re.on_frame(function()
    if TCR ~= ME or ME.result then return end
    if os.clock() - ME.t0 < 3.0 then return end
    if coop8_send_event ~= orig then coop8_send_event = orig end
    local broken = safe(best.s.get_field, best.s, "PastSpawnItem")
    local item = safe(best.s.get_field, best.s, "ChildItemSpawnInfo")
    local out = item and safe(item.call, item, "get_isSpawned")
    local G = coop8_gimmicks or {}
    local waiting = G.cage_pending and G.cage_pending[best.id] ~= nil
    local marked = G.cage_friend and G.cage_friend[best.id] ~= nil
    ME.result = ((broken == true and out == true and #ME.sent == 0 and not waiting and not marked) and "PASS" or "FAIL") ..
        string.format(" %s: after the friend's break, PastSpawnItem=%s, supply out=%s, cage messages sent back=%d, still waiting=%s, still marked the friend's=%s (want true, true, 0, false, false)",
            best.id, tostring(broken), tostring(out), #ME.sent, tostring(waiting), tostring(marked))
end)
return "running 3 s: the friend's break of " .. best.id
