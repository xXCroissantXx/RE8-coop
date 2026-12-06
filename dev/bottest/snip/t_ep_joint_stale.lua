-- t_ep_joint_stale.lua (dev test, playtest 2026-12-05: 26550 "InvalidOperationException" from via.Joint
-- get/set_LocalRotation in a few minutes, in both games). A lycan's joints looked up in its first moments out went
-- stale a moment later, and every snapshot and every drawn frame called them again: 13 joints, 30 times a second, for
-- minutes. Now a call that fails drops the lookup; nothing more is called on those joints, and they are looked up
-- again at most every 0.5 s. No joints are looked up in an enemy's first second here.
-- A made-up enemy (no game object): its joints throw like stale ones, then (after 0.6 s) work again.
-- Answers "running", then TEJS.result.
local E = coop8_enemies
if not (E and E.ep_values and E.jaw_of) then return "FAIL coop8_enemies.ep_values / jaw_of missing" end
local calls, lookups, stale = 0, 0, true
local function joint()
    return { call = function(_, m)
        calls = calls + 1
        if stale then error("InvalidOperationException (test)") end
        if m == "get_LocalRotation" then return Quaternion.new(1, 0, 0, 0) end
        if m == "get_LocalPosition" then return Vector3f.new(0, 0, 0) end
    end }
end
local tr = { call = function(_, m) if m == "getJointByName" then lookups = lookups + 1 return joint() end end }
local go = { call = function(_, m) if m == "get_Transform" then return tr end end }
-- a fresh enemy (out for 0.1 s): no lookup yet
local fresh = { id = "t/em1240_SpawnInfo_Fresh", go = go, t0 = os.clock() - 0.1 }
local fv = E.ep_values(fresh)
if fv ~= nil or lookups ~= 0 then return "FAIL a fresh enemy's joints were looked up (" .. lookups .. " lookups)" end
-- an enemy out for 5 s whose joints are stale: a second of snapshots (30 reads) and jaws
local e = { id = "t/em1240_SpawnInfo_Stale", go = go, t0 = os.clock() - 5 }
for _ = 1, 30 do E.ep_values(e) E.jaw_of(e) end
local c1, l1 = calls, lookups
if c1 > 2 then return "FAIL " .. c1 .. " calls on stale joints in 30 reads (at most 2 wanted)" end
local ME = { t0 = os.clock() }
TEJS = ME
re.on_frame(function()
    if TEJS ~= ME or ME.result then return end
    if os.clock() - ME.t0 < 0.6 then return end
    stale = false
    local v = E.ep_values(e)
    local q = E.jaw_of(e)
    if lookups <= l1 then ME.result = "FAIL the stale joints were never looked up again" return end
    if not v or not q then ME.result = "FAIL looked up again, but no values (" .. tostring(v) .. ", " .. tostring(q) .. ")" return end
    ME.result = "PASS " .. c1 .. " call(s) on stale joints in 30 reads, looked up again after 0.6 s and read"
end)
return "running: read TEJS.result after 1 s"
