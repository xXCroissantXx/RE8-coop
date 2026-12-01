-- t_look_guns.lua (dev test, the friend's body built here): every character holds the friend's real gun and carries
-- their real stowed long gun (owner 2026-11-30: "he is using his weapon kits not the guns I actually have"; v0.4.5 to
-- v0.5.1 drew the character's own weapons instead). Delivered here as from the friend: "wequip" of the LEMI and
-- "wback" of the M1897, then "look" of each character in turn: the model in hand must be the LEMI itself (with
-- joints) and the one on the back the M1897 itself, both drawn while the body is, and stay so for HOLD s (a model
-- swapped in once a file has loaded shows up within that). While the test runs, the real friend's own wequip / wback
-- / wparts / look events are held back (their re-sends every 10 s would undo the delivered ones); they come back with
-- the friend's next re-send after.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
local W = coop8_weapons
if not (W and W.F and W.BACK and coop8_ghost_look_state and coop8_look_by_key and coop8_event_handlers) then return "FAIL: no weapon / look functions" end
if not coop8_ghost_body() then return "SKIP: no friend's body built here" end
local HOLD, WAIT = 3, 25
local LEMI, M1897 = "Character/It/it02/000/it02_000_Handgun_01", "Character/It/it02/020/it02_020_Shotgun_01"
local ME = { i = 1, t = os.clock(), ok = true, notes = {} }
TLG = ME
-- the real friend's events that would undo ours are held back while this test runs
local HELD = { "^wequip ", "^wback ", "^wparts ", "^look " }
local function wrap(h)
    return function(text)
        if TLG == ME and not ME.result and not ME.delivering then
            for _, p in ipairs(HELD) do if text:find(p) then return end end
        end
        return h(text)
    end
end
local orig, wrapped = {}, {}
for i, h in ipairs(coop8_event_handlers) do orig[i], wrapped[i] = h, wrap(h) coop8_event_handlers[i] = wrapped[i] end
local function unwrap()
    for i, w in pairs(wrapped) do if coop8_event_handlers[i] == w then coop8_event_handlers[i] = orig[i] end end
end
local function deliver(text)
    ME.delivering = true
    for _, h in ipairs(coop8_event_handlers) do pcall(h, text) end
    ME.delivering = false
end
local function joints(go)
    local tr = go and safe(go.call, go, "get_Transform")
    local js = tr and safe(tr.call, tr, "get_Joints")
    return js and #js:get_elements() or 0
end
local function drawn(go) return go ~= nil and safe(go.call, go, "get_DrawSelf") == true end
local function mesh_path(go)
    local m = go and safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.render.Mesh"))
    local r = m and safe(m.call, m, "getMesh")
    local p = r and safe(r.call, r, "get_ResourcePath")
    return p and p:gsub("%.mesh$", ""):lower() or nil
end
local function is(go, path) return mesh_path(go) == path:lower() end
local function phase(key, extra)
    local send = { "look " .. key }
    for _, t in ipairs(extra or {}) do send[#send + 1] = t end
    return { send = send, key = key,
      check = function()
          local st = coop8_ghost_look_state()
          local _, shown = coop8_ghost_body()
          local F, B = W.F, W.BACK
          return st.built_as == key and shown and is(F.go, LEMI) and is(B.go, M1897) and joints(F.go) > 0 and joints(B.go) > 0
              and drawn(F.go) and drawn(B.go)
      end }
end
local PHASES = {
    phase("chris_coat", { "wequip ri3046_Inventory " .. LEMI .. " R_Wep 0 0 0 0 0 0 1", "wback " .. M1897 }),
    phase("chris_gear"), phase("chris_nv"), phase("rose"), phase("heisenberg"), phase("ethan"),
}
for _, t in ipairs(PHASES[1].send) do deliver(t) end
re.on_frame(function()
    if TLG ~= ME or ME.result then return end
    local now = os.clock()
    local ph = PHASES[ME.i]
    local ok, note = nil, nil
    if ph.check() then
        ME.since = ME.since or now
        if now - ME.since >= HOLD then ok, note = true, ph.key .. ": the LEMI in hand, the M1897 on the back" end
    else
        ME.since = nil
    end
    if ok == nil and now - ME.t < WAIT then return end
    if ok == nil then
        local st = coop8_ghost_look_state()
        ok, note = false, string.format("%s: not held %d s within %d s (built as %s, hand %s drawn %s, back %s drawn %s)", ph.key, HOLD, WAIT,
            tostring(st.built_as), tostring(mesh_path(W.F.go)), tostring(drawn(W.F.go)), tostring(mesh_path(W.BACK.go)), tostring(drawn(W.BACK.go)))
    end
    ME.notes[#ME.notes + 1] = note
    ME.ok = ME.ok and ok
    ME.i, ME.t, ME.since = ME.i + 1, now, nil
    if ME.i > #PHASES then unwrap() ME.result = (ME.ok and "PASS " or "FAIL ") .. table.concat(ME.notes, " | ") return end
    for _, t in ipairs(PHASES[ME.i].send) do deliver(t) end
end)
return "running: the real guns on chris_coat, chris_gear, chris_nv, rose, heisenberg, ethan"
