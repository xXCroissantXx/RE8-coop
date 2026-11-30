-- t_look_guns.lua (dev test, the friend's body built here): the friend's gun in hand and their stowed long gun are drawn
-- as their character's own models (coop8_weapons.lua, COOP8_LOOKS guns; 2026-11-30). Delivered here as from the friend:
-- "look chris_coat", "wequip" of the LEMI and "wback" of the M1897: within the wait the gun in hand is drawn as Chris's
-- handgun (with joints: its file is loaded first) and the stowed shotgun on his back as itself (the weapon type is kept:
-- Chris has no shotgun of his own), both drawn while the body is; then "look heisenberg": the gun in hand not drawn (his
-- guns aren't) and nothing on his back; then
-- "look ethan": the LEMI and the M1897 themselves. (The friend's own state comes back with their next re-send.)
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
local W = coop8_weapons
if not (W and W.F and W.BACK and coop8_ghost_look_state and coop8_look_by_key) then return "FAIL: no weapon / look functions" end
if not coop8_ghost_body() then return "SKIP: no friend's body built here" end
local function deliver(text) for _, h in ipairs(coop8_event_handlers or {}) do pcall(h, text) end end
local LEMI, M1897 = "Character/It/it02/000/it02_000_Handgun_01", "Character/It/it02/020/it02_020_Shotgun_01"
local function joints(go)
    local tr = go and safe(go.call, go, "get_Transform")
    local js = tr and safe(tr.call, tr, "get_Joints")
    return js and #js:get_elements() or 0
end
local function drawn(go) return go ~= nil and safe(go.call, go, "get_DrawSelf") == true end
local function state(key)
    local st = coop8_ghost_look_state()
    local _, shown = coop8_ghost_body()
    return st.built_as == key, shown, W.F, W.BACK
end
local PHASES = {
    { send = { "look chris_coat", "wequip ri3046_Inventory " .. LEMI .. " R_Wep 0 0 0 0 0 0 1", "wback " .. M1897 }, wait = 15,
      check = function()
          local c = coop8_look_by_key("chris_coat")
          local built, shown, F, B = state("chris_coat")
          if not built or not shown or F.dpath ~= c.guns.handgun or B.built ~= M1897 then return nil end
          if joints(F.go) == 0 or joints(B.go) == 0 or not drawn(F.go) or not drawn(B.go) then return nil end
          return true, string.format("chris_coat: hand %s (%d joints), back %s (%d joints), both drawn", F.dpath:gsub("^.*/", ""), joints(F.go), B.built:gsub("^.*/", ""), joints(B.go))
      end },
    { send = { "look heisenberg" }, wait = 12,
      check = function()
          local built, shown, F, B = state("heisenberg")
          if not built or not shown or F.dpath ~= false or drawn(F.go) or drawn(B.go) then return nil end
          return true, "heisenberg: gun in hand not drawn, nothing on his back"
      end },
    { send = { "look ethan" }, wait = 12,
      check = function()
          local built, shown, F, B = state("ethan")
          if not built or not shown or F.dpath ~= LEMI or B.built ~= M1897 or not drawn(F.go) or not drawn(B.go) then return nil end
          return true, "ethan: the LEMI in hand, the M1897 on his back"
      end },
}
local ME = { i = 1, t = os.clock(), ok = true, notes = {} }
TLG = ME
for _, t in ipairs(PHASES[1].send) do deliver(t) end
re.on_frame(function()
    if TLG ~= ME or ME.result then return end
    local now = os.clock()
    local ph = PHASES[ME.i]
    local ok, note = ph.check()
    if ok == nil and now - ME.t < ph.wait then return end
    if ok == nil then
        local st = coop8_ghost_look_state()
        ok, note = false, string.format("%s: not done in %d s (built as %s, hand %s drawn %s, back %s drawn %s)", ph.send[1], ph.wait,
            tostring(st.built_as), tostring(W.F.dpath), tostring(drawn(W.F.go)), tostring(W.BACK.built), tostring(drawn(W.BACK.go)))
    end
    ME.notes[#ME.notes + 1] = note
    ME.ok = ME.ok and ok
    ME.i, ME.t = ME.i + 1, now
    if ME.i > #PHASES then ME.result = (ME.ok and "PASS " or "FAIL ") .. table.concat(ME.notes, " | ") return end
    for _, t in ipairs(PHASES[ME.i].send) do deliver(t) end
end)
return "running: guns as chris_coat, heisenberg, ethan"
