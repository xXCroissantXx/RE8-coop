-- t_look_recv.lua (dev test, the friend's body built here): "look <key>" from the friend builds their body here again as
-- that character, and "look ethan" (or a key this version doesn't know) as Ethan again (2026-11-30: the character's
-- first mesh is the animated root). Built as a character: one object per part, the root the first part and the others
-- on it, each with joints (a part set before its file was loaded never gets them), drawn while the body is shown, the
-- root with its constraint layers (twist, muscle, its own) and its chain, a part with its own chain (the coats), its
-- face playing (when it has one, within the wait). As Ethan: no character, Ethan's third-person root, 3 constraint
-- layers. Phases: chris_coat, no_such_one, rose, ethan.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
if not (coop8_ghost_body and coop8_ghost_look_state and coop8_look_by_key) then return "FAIL: no look functions" end
if not coop8_ghost_body() then return "SKIP: no friend's body built here" end
local function deliver(text) for _, h in ipairs(coop8_event_handlers or {}) do pcall(h, text) end end
local function comp(go, tn) return safe(go.call, go, "getComponent(System.Type)", sdk.typeof(tn)) end
local function layers(go) local jc = comp(go, "via.motion.JointConstraints") return jc and safe(jc.call, jc, "getLayerCount") or 0 end
local function dressed_ok(key)
    local st = coop8_ghost_look_state()
    local r, shown = coop8_ghost_body()
    local c = coop8_look_by_key(key)
    if not r or st.key ~= key or not st.dressed or #st.objs ~= #c.parts then return nil end
    if c.facial and not st.face then return nil end
    local rtr = r:call("get_Transform")
    local on_root, with_joints, drawn = 0, 0, 0
    for i, go in ipairs(st.objs) do
        local tr = go:call("get_Transform")
        if (i == 1 and go == r) or (i > 1 and safe(function() return tr:call("get_Parent"):get_address() end) == rtr:get_address()) then on_root = on_root + 1 end
        local js = tr:call("get_Joints")
        if js and #js:get_elements() > 0 then with_joints = with_joints + 1 end
        if go:call("get_DrawSelf") then drawn = drawn + 1 end
    end
    local want = #c.parts
    local chain_ok = (c.chain == nil) or comp(r, "via.motion.Chain") ~= nil
    for i in pairs(c.part_chain or {}) do chain_ok = chain_ok and comp(st.objs[i], "via.motion.Chain") ~= nil end
    local lay = layers(r)
    local ok = on_root == want and with_joints == want and (not shown or drawn == want) and chain_ok and lay == 2 + #(c.jcns or {})
    return ok, string.format("%s: %d parts (want %d), %d on the root, %d with joints, %d drawn (shown %s), chains %s, %d constraint layers, face %s, lift %.3f",
        key, #st.objs, want, on_root, with_joints, drawn, tostring(shown), tostring(chain_ok), lay, tostring(st.face), st.lift)
end
local function undressed_ok()
    local st = coop8_ghost_look_state()
    local r = coop8_ghost_body()
    if not r or st.key ~= "ethan" or st.dressed or st.built_as ~= "ethan" then return nil end
    local m = comp(r, "via.render.Mesh")
    local path = safe(function() return m:call("getMesh"):call("get_ResourcePath") end) or ""
    local lay = layers(r)
    return path:find("ch01_1201", 1, true) ~= nil and lay == 3, string.format("ethan: root %s, %d constraint layers", path:gsub("^.*/", ""), lay)
end
local PHASES = {
    { send = "look chris_coat", check = function() return dressed_ok("chris_coat") end, wait = 12 },
    { send = "look no_such_one", check = undressed_ok, wait = 5 },
    { send = "look rose", check = function() return dressed_ok("rose") end, wait = 12 },
    { send = "look ethan", check = undressed_ok, wait = 5 },
}
local ME = { i = 1, t = os.clock(), ok = true, notes = {} }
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
return "running: look chris_coat, no_such_one, rose, ethan"
