-- t_look_hair.lua (dev test, the friend's body built here): a character whose hair material has no colour of its own
-- (Rose's and Heisenberg's say BaseColor 1, 1, 1: they drew pale, white-blond strands, owner 2026-11-30: "roses hair
-- is messed up for her model") has its hair coloured (COOP8_LOOKS hair = { part, { r, g, b } }): delivered "look rose"
-- then "look heisenberg", the hair part's Hair materials hold that colour within the wait (and Rose's Cap_Mat keeps
-- its own); "look chris_coat": his hair keeps the colour its own material gives it (0.60 grey). Then "look ethan".
-- Rose's hair texture is also faint: at her material's own cut-off (DissolveThreshold 0.45) most of each strand was cut
-- away and her hair drew as a thin see-through net, front and back (owner 2026-12-01: "roses hair is still messed up";
-- bots 2026-12-02: full strands at 0.15, the colour alone changed nothing). So her Hair materials must hold 0.15 too,
-- and Heisenberg's keep their own 0.30.
-- The real friend's look events are held back meanwhile (as t_look_guns).
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
if not (coop8_ghost_look_state and coop8_look_by_key and coop8_event_handlers) then return "FAIL: no look functions" end
if not coop8_ghost_body() then return "SKIP: no friend's body built here" end
local WAIT = 20
local ME = { i = 1, t = os.clock(), ok = true, notes = {} }
TLH = ME
local function wrap(h)
    return function(text)
        if TLH == ME and not ME.result and not ME.delivering and text:find("^look ") then return end
        return h(text)
    end
end
local orig, wrapped = {}, {}
for i, h in ipairs(coop8_event_handlers) do orig[i], wrapped[i] = h, wrap(h) coop8_event_handlers[i] = wrapped[i] end
local function unwrap() for i, w in pairs(wrapped) do if coop8_event_handlers[i] == w then coop8_event_handlers[i] = orig[i] end end end
local function deliver(text)
    ME.delivering = true
    for _, h in ipairs(coop8_event_handlers) do pcall(h, text) end
    ME.delivering = false
end
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
-- { material name = { r, g, b, thr = DissolveThreshold } } of the BaseColors on the friend's part object named name
local function colours(name)
    for _, tr in ipairs(scene:call("findComponents(System.Type)", sdk.typeof("via.Transform")):get_elements()) do
        local go = safe(tr.call, tr, "get_GameObject")
        if go and safe(go.call, go, "get_Name") == name then
            local m = safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.render.Mesh"))
            if not (m and safe(m.call, m, "get_MaterialReady")) then return nil end
            local out = {}
            for i = 0, (safe(m.call, m, "get_MaterialNum") or 0) - 1 do
                for k = 0, (safe(m.call, m, "getMaterialVariableNum", i) or 0) - 1 do
                    if safe(m.call, m, "getMaterialVariableName", i, k) == "BaseColor" then
                        local v = safe(m.call, m, "getMaterialFloat4", i, k)
                        if v then out[safe(m.call, m, "getMaterialName", i) or i] = { v.x, v.y, v.z } end
                    end
                end
                for k = 0, (safe(m.call, m, "getMaterialVariableNum", i) or 0) - 1 do
                    local c = out[safe(m.call, m, "getMaterialName", i) or i]
                    if c and safe(m.call, m, "getMaterialVariableName", i, k) == "DissolveThreshold" then c.thr = safe(m.call, m, "getMaterialFloat", i, k) end
                end
            end
            return out
        end
    end
end
local function near(a, b) return a and b and math.abs(a[1] - b[1]) < 0.01 and math.abs(a[2] - b[2]) < 0.01 and math.abs(a[3] - b[3]) < 0.01 end
local function fmt(c) return c and string.format("(%.2f %.2f %.2f%s)", c[1], c[2], c[3], c.thr and string.format(" cut %.2f", c.thr) or "") or "-" end
-- want: the colour every Hair material must hold (nil: its own); keep: { material = colour } that must stay;
-- thr: the DissolveThreshold every Hair material must hold (nil: not looked at)
local function hair_phase(key, part, want, keep, thr)
    return { key = key, part = part, check = function()
        if coop8_ghost_look_state().built_as ~= key then return nil end
        local cols = colours(part)
        if not cols then return nil end
        local hairs = 0
        for mn, col in pairs(cols) do
            local is_hair = tostring(mn):find("Hair") ~= nil
            if is_hair then hairs = hairs + 1 end
            if want and is_hair and not near(col, want) then return nil end
            if keep and keep[mn] and not near(col, keep[mn]) then return nil end
            if thr and is_hair and not (col.thr and math.abs(col.thr - thr) < 0.01) then return nil end
        end
        if hairs == 0 then return nil end
        local parts = {}
        for mn, col in pairs(cols) do parts[#parts + 1] = tostring(mn) .. fmt(col) end
        table.sort(parts)
        return true, key .. ": " .. table.concat(parts, " ")
    end }
end
local PHASES = {
    hair_phase("rose", "coop8_friend_ch01_6040_hair", { 0.70, 0.53, 0.36 }, { Cap_Mat = { 1, 1, 1 } }, 0.15),     -- dirty blonde
    hair_phase("heisenberg", "coop8_friend_ch03_5040_hair", { 0.30, 0.22, 0.16 }, nil, 0.30),                -- dark brown
    hair_phase("chris_coat", "coop8_friend_ch09_3040_hair", nil, { Hair_Mat = { 0.6, 0.6, 0.6 } }),
}
deliver("look " .. PHASES[1].key)
re.on_frame(function()
    if TLH ~= ME or ME.result then return end
    local now = os.clock()
    local ph = PHASES[ME.i]
    local ok, note = ph.check()
    if ok == nil and now - ME.t < WAIT then return end
    if ok == nil then
        local cols = colours(ph.part) or {}
        local parts = {}
        for mn, col in pairs(cols) do parts[#parts + 1] = tostring(mn) .. fmt(col) end
        ok, note = false, string.format("%s: not in %d s (built as %s; %s)", ph.key, WAIT, tostring(coop8_ghost_look_state().built_as), table.concat(parts, " "))
    end
    ME.notes[#ME.notes + 1] = note
    ME.ok = ME.ok and ok
    ME.i, ME.t = ME.i + 1, now
    if ME.i > #PHASES then
        deliver("look ethan")
        unwrap()
        ME.result = (ME.ok and "PASS " or "FAIL ") .. table.concat(ME.notes, " | ")
        return
    end
    deliver("look " .. PHASES[ME.i].key)
end)
return "running: hair colours (and Rose's cut-off) on rose, heisenberg, chris_coat"
