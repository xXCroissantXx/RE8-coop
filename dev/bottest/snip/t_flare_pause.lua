-- t_flare_pause.lua (dev test, playtest 2026-12-05, owner: "whenever you're paused as Chris his jacket starts flaring
-- up"). The coat flare turns each strand 8 degrees on top of what the animation and the chains left in the joint.
-- Paused, nothing rewrites the joint, so the turn must not be added again: a second frame with the joint untouched
-- leaves it at 8 degrees; once the joint is rewritten (the animation runs again) the next frame turns it again.
-- Made-up joints (no game object): a hip and one strand, bone 1 below it to the side (no parents: local = world).
local fon = coop8_ghost_flare_on
if not fon then return "FAIL coop8_ghost_flare_on missing" end
local function J(px, py, pz)
    local o = { p = Vector3f.new(px, py, pz), q = Quaternion.new(1, 0, 0, 0) }
    o.call = function(self, m, a)
        if m == "get_Position" then return self.p end
        if m == "get_Rotation" or m == "get_LocalRotation" then return self.q end
        if m == "set_Rotation" then self.q = a end
    end
    return o
end
local hip, j1, j2 = J(0, 1, 0), J(0.2, 0.9, 0), J(0.2, 0.5, 0)
local names = { Hip = hip, coat_0_1 = j1, coat_0_2 = j2 }
local rtr = { call = function(_, m, n) if m == "getJointByName" then return names[n] end end }
local function deg(q) return math.deg(2 * math.acos(math.min(1, math.abs(q.w)))) end
local st = {}
fon(st, "test root", rtr, { 1, 8 })
local a1 = deg(j1.q)
fon(st, "test root", rtr, { 1, 8 })                 -- a paused frame: nothing rewrote the joint
local a2 = deg(j1.q)
fon(st, "test root", rtr, { 1, 8 })
local a3 = deg(j1.q)
j1.q = Quaternion.new(1, 0, 0, 0)                   -- the animation and the chains wrote it again
fon(st, "test root", rtr, { 1, 8 })
local a4 = deg(j1.q)
local msg = string.format("turns %.2f, paused %.2f, %.2f, rewritten %.2f degrees", a1, a2, a3, a4)
if math.abs(a1 - 8) > 0.1 then return "FAIL the first frame didn't turn it 8 degrees: " .. msg end
if math.abs(a2 - 8) > 0.1 or math.abs(a3 - 8) > 0.1 then return "FAIL paused frames turned it further: " .. msg end
if math.abs(a4 - 8) > 0.1 then return "FAIL a rewritten joint wasn't turned again: " .. msg end
return "PASS " .. msg
