-- t_coat_still.lua (dev test, instant; a coat with mirrored strands drawn here: our own body in third person as
-- chris_coat or heisenberg, or the friend's body as one). Paused, nothing puts the coat's bones back between frames, so
-- coop8_ghost's coat.follow runs again and again on what it wrote itself (bots 2026-12-05, t_coat_pause.py: Chris's
-- front-left strands crept 6-9 cm in 4 s paused; Heisenberg's grew without end, 10^38 m, then NaN, in 4 s). Here it
-- runs 200 times in a row within one frame, as 200 paused frames would; the game puts the bones back next frame.
-- PASS: every bone it turns keeps a unit turn (|q| within 1e-4 of 1), and each mirrored strand's tip stays within
-- 5 mm (in the frame of Spine_2, which the coat hangs from) of where the first run put it.
local C = coop8_ghost_coat
if not C then return "FAIL coop8_ghost_coat missing" end
-- only a coat drawn now: the states keep the last body they were set up on (bot B 2026-12-05, back in first person
-- after a third-person session as chris_coat: its old body's joints threw "Invoke threw an exception"); coat.apply sets
-- one up again whenever its body changes, as long as that body's look has a chained coat
local st, who
local ss = coop8_ghost_self_state and coop8_ghost_self_state()
local own_look = ss and ss.key and coop8_look_by_key and coop8_look_by_key(ss.key)
if ss and ss.shown and (ss.objs or 0) > 0 and C.part_of(own_look) and C.s.mirror and #C.s.mirror > 0 then
    st, who = C.s, "our own body"
else
    local g, shown = coop8_ghost_body()
    if shown and g ~= nil and C.g.root == g and C.g.mirror and #C.g.mirror > 0 then st, who = C.g, "the friend's body" end
end
if not st then return "SKIP no coat with mirrored strands drawn here (chris_coat or heisenberg, third person or the friend's)" end
local sp = st.rtr:call("getJointByName", "Spine_2")
local function nq(q) return math.sqrt(q.w * q.w + q.x * q.x + q.y * q.y + q.z * q.z) end
local function tips()
    local p0, q = sp:call("get_Position"), sp:call("get_Rotation")
    local qi, out = q:conjugate(), {}
    for i, e in ipairs(st.mirror) do
        local p = e.dst[e.last + 1]:call("get_Position")
        out[i] = qi * Vector3f.new(p.x - p0.x, p.y - p0.y, p.z - p0.z)
    end
    return out
end
C.follow(st)
local t1 = tips()
local worst_n, worst_d, bad = 0, 0, nil
for _ = 2, 200 do
    local ok, err = pcall(C.follow, st)
    if not ok then bad = tostring(err) break end
end
for _, e in ipairs(st.mirror) do
    for k = 2, e.last do
        local n = nq(e.dst[k]:call("get_LocalRotation"))
        if n ~= n or math.abs(n - 1) > worst_n then worst_n = (n ~= n) and math.huge or math.abs(n - 1) end
    end
end
local t2 = tips()
for i = 1, #t1 do
    local a, b = t1[i], t2[i]
    local d = math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2)
    if d ~= d or d > worst_d then worst_d = (d ~= d) and math.huge or d end
end
local msg = string.format("%s, %d mirrored strands, 200 runs: |q| off 1 by up to %.2g, tips moved up to %.4f m", who,
    #st.mirror, worst_n, worst_d)
if bad then return "FAIL coat.follow failed: " .. bad end
if worst_n > 1e-4 then return "FAIL the turns grew: " .. msg end
if worst_d > 0.005 then return "FAIL the strands moved: " .. msg end
return "PASS " .. msg
