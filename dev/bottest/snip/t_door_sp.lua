-- t_door_sp.lua (dev test, review M9 2026-11-29): a door's request object is made once per door id, not once per
-- entry: the friend opens a shut door here, its entry is dropped (as when the door unloads and loads again), the
-- friend shuts it, and the same object is used again (no new one made). Needs a shut, unlocked door nearby (slot 3:
-- the house). Answers "running", then TDS.result.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local W = coop8_world
if not (W and W.door_sp) then return "FAIL coop8_world.door_sp missing (the object is kept per entry)" end
local p = B.player():call("get_Transform"):call("get_Position")
local best, bd
for _, c in ipairs(B.find_all("app.DoorBehavior")) do
    local go = c:call("get_GameObject")
    local q = go:call("get_Transform"):call("get_Position")
    local d = (q.x - p.x) ^ 2 + (q.z - p.z) ^ 2
    if c:get_field("DoorState") == 474011919 and not safe(c.call, c, "IsLocked") and (not bd or d < bd) then best, bd = c, d end
end
-- (none: the door tests of both games opened them - doors are shared - so it proves nothing here: load slot 3 again)
if not best then return "SKIP t_door_sp: no shut unlocked door here (the door tests opened them; load slot 3 again)" end
local go = best:call("get_GameObject")
local q = go:call("get_Transform"):call("get_Position")
local id = string.format("%s@%.1f,%.1f,%.1f", go:call("get_Name"):gsub("%s", "_"), q.x, q.y, q.z)
local function send(state) for _, h in ipairs(coop8_event_handlers) do pcall(h, "door " .. id .. " " .. state .. " 1 90.0 90.0 0") end end
local ME = { id = id, c = best, t0 = os.clock(), step = 1 }
TDS = ME
send("3232296810")                                   -- the friend opened it
re.on_frame(function()
    if TDS ~= ME or ME.result then return end
    local t = os.clock() - ME.t0
    if ME.step == 1 and t > 1.5 then
        ME.sp1 = W.door_sp[id]
        ME.made1 = W.door_sp_made or 0
        W.doors[id] = nil                            -- the entry goes (the door unloaded): made again on the next look
        ME.step = 2
    elseif ME.step == 2 and t > 2.0 then
        ME.again = W.doors[id] ~= nil
        send("474011919")                            -- the friend shut it
        ME.step = 3
    elseif ME.step == 3 and t > 4.5 then
        local sp2 = W.door_sp[id]
        local same = ME.sp1 ~= nil and sp2 ~= nil and safe(ME.sp1.get_address, ME.sp1) == safe(sp2.get_address, sp2)
        local made2 = W.door_sp_made or 0
        local shut = ME.c:get_field("DoorState")
        local bad = {}
        if not ME.sp1 then bad[#bad + 1] = "no object after the open" end
        if not ME.again then bad[#bad + 1] = "the entry wasn't made again" end
        if not same then bad[#bad + 1] = "a different object after the entry was made again" end
        if made2 ~= ME.made1 then bad[#bad + 1] = string.format("objects made %d -> %d", ME.made1, made2) end
        ME.result = (#bad == 0 and "PASS" or ("FAIL " .. table.concat(bad, "; "))) ..
            string.format(" (%s: one object, made %d, state now %s)", id, made2, tostring(shut))
    end
end)
return "running: read TDS.result after 5 s (" .. id .. ")"
