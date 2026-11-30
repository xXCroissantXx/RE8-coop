-- t_look_recv.lua (dev test, the friend's body built here): "look <key>" from the friend dresses their body here as
-- that character, and "look ethan" (or a key this version doesn't know) takes it off again.
-- Dressed: one object per part of the character, each on the body's root and with joints (a part set before its file
-- was loaded never gets them), drawn while the body is shown, its right hand within 15 cm of the body's (the part
-- follows the body's animated skeleton: in the bind pose the arms are out, ~0.7 m away), and Ethan's own meshes not
-- drawn. Undressed: no parts left, Ethan's drawn again (while shown). Phases: elena, no_such_one, anton, ethan.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
if not (coop8_ghost_body and coop8_ghost_look_state and coop8_look_by_key) then return "FAIL: no look functions" end
local root = coop8_ghost_body()
if not root then return "SKIP: no friend's body built here" end
local function deliver(text) for _, h in ipairs(coop8_event_handlers or {}) do pcall(h, text) end end
local function hand_gap(go)
    local a = safe(function() return root:call("get_Transform"):call("getJointByName", "R_Hand"):call("get_Position") end)
    local b = safe(function() return go:call("get_Transform"):call("getJointByName", "R_Hand"):call("get_Position") end)
    if not (a and b) then return nil end
    return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2)
end
local function dressed_ok(key)
    local st = coop8_ghost_look_state()
    local r, shown = coop8_ghost_body()
    if not r or st.key ~= key or not st.dressed then return nil end
    local rtr = r:call("get_Transform")
    local on_root, with_joints, drawn, gap = 0, 0, 0, nil
    for _, go in ipairs(st.objs) do
        local tr = go:call("get_Transform")
        local par = safe(tr.call, tr, "get_Parent")
        if par and par:get_address() == rtr:get_address() then on_root = on_root + 1 end
        local js = safe(tr.call, tr, "get_Joints")
        if js and #js:get_elements() > 0 then with_joints = with_joints + 1 end
        if safe(go.call, go, "get_DrawSelf") == true then drawn = drawn + 1 end
        local g = hand_gap(go)
        if g and (gap == nil or g < gap) then gap = g end
    end
    local want = #coop8_look_by_key(key).parts
    local ethan_drawn = safe(r.call, r, "get_DrawSelf") == true
    local ok = #st.objs == want and on_root == want and with_joints == want and gap ~= nil and gap < 0.15
        and ethan_drawn == false and (not shown or drawn == want)
    return ok, string.format("%s: %d/%d parts, %d on the root, %d with joints, %d drawn (shown=%s), hand gap %s m, Ethan drawn=%s",
        key, #st.objs, want, on_root, with_joints, drawn, tostring(shown), gap and string.format("%.3f", gap) or "?", tostring(ethan_drawn))
end
local function undressed_ok()
    local st = coop8_ghost_look_state()
    local r, shown = coop8_ghost_body()
    if not r or st.key ~= "ethan" or st.dressed or #st.objs > 0 then return nil end
    local ethan_drawn = safe(r.call, r, "get_DrawSelf") == true
    return (not shown) or ethan_drawn, string.format("ethan: 0 parts, Ethan drawn=%s (shown=%s)", tostring(ethan_drawn), tostring(shown))
end
local PHASES = {
    { send = "look elena", check = function() return dressed_ok("elena") end, wait = 10 },
    { send = "look no_such_one", check = undressed_ok, wait = 3 },
    { send = "look anton", check = function() return dressed_ok("anton") end, wait = 10 },
    { send = "look ethan", check = undressed_ok, wait = 3 },
}
local ME = { i = 1, t = os.clock(), notes = {}, ok = true }
TLR = ME
deliver(PHASES[1].send)
re.on_frame(function()
    if TLR ~= ME or ME.result then return end
    local now = os.clock()
    local ph = PHASES[ME.i]
    local ok, note = ph.check()
    if ok == nil and now - ME.t < ph.wait then return end
    if ok == nil then
        local st = coop8_ghost_look_state()
        ok, note = false, string.format("%s: not done in %d s (key %s, dressed %s, %d parts, waiting %s)", ph.send, ph.wait,
            tostring(st.key), tostring(st.dressed), #st.objs, tostring(st.waiting))
    end
    ME.notes[#ME.notes + 1] = note
    ME.ok = ME.ok and ok
    ME.i, ME.t = ME.i + 1, now
    if ME.i > #PHASES then
        ME.result = (ME.ok and "PASS " or "FAIL ") .. table.concat(ME.notes, " | ")
        return
    end
    deliver(PHASES[ME.i].send)
end)
return "running: look elena, no_such_one, anton, ethan"
