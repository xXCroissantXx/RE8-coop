-- t_self_head.lua (dev test, a third-person game, ~20 s): our own character in third person, as Chris (tactical
-- gear): it has its eyes (owner 2026-11-30: "chris is missing his eyes"; the part ch09_3030_eyes), and its head parts
-- (face, eyes, hair) are hidden while the camera is at its head - a first-person moment such as putting Rose in her
-- crib - and drawn again after (owner 2026-11-30: "I can see heisenbergs face in first person"). The camera's distance
-- is faked with coop8_test_head_near (the head counts as "at the camera" within that many metres). The pick from
-- before is put back after.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
if not (coop8_ghost_self_state and coop8_set_look and coop8_ghost_is_head_part) then return "FAIL: no self functions" end
local function tps_mode() local m = sdk.find_type_definition("app.UtilApp"):get_method("isTPSGameMode") local ok, v = pcall(m.call, m, nil) return ok and v == true end
if not tps_mode() then return "SKIP: a first-person game" end
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local function parts()
    local out = {}
    for _, tr in ipairs(scene:call("findComponents(System.Type)", sdk.typeof("via.Transform")):get_elements()) do
        local go = safe(tr.call, tr, "get_GameObject")
        local name = go and safe(go.call, go, "get_Name")
        if name and name:find("^coop8_self_") and name ~= "coop8_self_weapon" then
            out[#out + 1] = { name = name, go = go, head = coop8_ghost_is_head_part(name) }
        end
    end
    return out
end
local ME = { t0 = os.clock(), before = coop8_my_look or "ethan", phase = "build", notes = {} }
TSH = ME
coop8_test_head_near = nil
coop8_set_look("chris_gear")
local function finish(ok, text)
    coop8_test_head_near = nil
    coop8_set_look(ME.before)
    ME.result = (ok and "PASS " or "FAIL ") .. text
end
re.on_frame(function()
    if TSH ~= ME or ME.result then return end
    local now = os.clock()
    local st = coop8_ghost_self_state()
    if ME.phase == "build" then
        if st.key == "chris_gear" and st.shown then
            local ps, eyes, heads, drawn = parts(), false, 0, 0
            for _, p in ipairs(ps) do
                if p.name:find("eyes", 1, true) and safe(p.go.call, p.go, "get_DrawSelf") == true then eyes = true end
                if p.head then heads = heads + 1 end
                if safe(p.go.call, p.go, "get_DrawSelf") == true then drawn = drawn + 1 end
            end
            ME.notes[#ME.notes + 1] = string.format("built: %d parts, %d head, eyes %s, drawn %d, hidden %s", #ps, heads, tostring(eyes), drawn, tostring(st.head_hidden))
            if not eyes then return finish(false, table.concat(ME.notes, "; ") .. " (no eyes)") end
            if heads == 0 or st.head_hidden then return finish(false, table.concat(ME.notes, "; ")) end
            ME.phase, ME.t1 = "near", now
            coop8_test_head_near = 10.0          -- the camera counts as at the head
        elseif now - ME.t0 > 15 then return finish(false, "Chris (tactical gear) not built in 15 s: " .. tostring(st.key) .. " shown " .. tostring(st.shown)) end
    elseif ME.phase == "near" and now - ME.t1 > 1.0 then
        local head_off, body_on = 0, 0
        local ps = parts()
        for _, p in ipairs(ps) do
            local d = safe(p.go.call, p.go, "get_DrawSelf") == true
            if p.head and not d then head_off = head_off + 1 end
            if not p.head and d then body_on = body_on + 1 end
        end
        ME.notes[#ME.notes + 1] = string.format("camera at the head: hidden %s, head parts off %d, other parts drawn %d", tostring(st.head_hidden), head_off, body_on)
        ME.near_ok = st.head_hidden and head_off == st.head_parts and body_on > 0
        ME.phase, ME.t2 = "away", now
        coop8_test_head_near = nil
    elseif ME.phase == "away" and now - ME.t2 > 1.0 then
        local head_on = 0
        for _, p in ipairs(parts()) do if p.head and safe(p.go.call, p.go, "get_DrawSelf") == true then head_on = head_on + 1 end end
        ME.notes[#ME.notes + 1] = string.format("camera back: hidden %s, head parts drawn %d of %d", tostring(st.head_hidden), head_on, st.head_parts)
        finish(ME.near_ok == true and not st.head_hidden and head_on == st.head_parts, table.concat(ME.notes, "; "))
    end
end)
return "running"
