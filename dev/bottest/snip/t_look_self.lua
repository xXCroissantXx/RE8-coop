-- t_look_self.lua (dev test, a third-person game): our own character in third person (coop8_ghost.lua update_self,
-- 2026-11-30). Picking Rose: within the wait our player is drawn as her (every part made, with joints, drawn) and our
-- player's own third-person Ethan meshes off; picking Ethan: her parts gone and every one of those meshes on again. The
-- pick from before is put back after.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
if not (coop8_ghost_self_state and coop8_set_look and coop8_look_by_key) then return "FAIL: no self functions" end
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local function ethan_meshes()
    local list = {}
    local function walk(tr, d)
        if d > 3 then return end
        local go = tr:call("get_GameObject")
        local m = safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.render.Mesh"))
        local p = m and safe(function() return m:call("getMesh"):call("get_ResourcePath") end)
        if p and p:find("_GE/Character/Ch/ch01/1200/", 1, true) then list[#list + 1] = m end
        local ch = safe(tr.call, tr, "get_Child")
        while ch do walk(ch, d + 1) ch = safe(ch.call, ch, "get_Next") end
    end
    walk(B.player():call("get_Transform"), 0)
    return list
end
if #ethan_meshes() == 0 then return "SKIP: not a third-person game (our player isn't the third-person Ethan)" end
local function self_parts()
    local n, joints, drawn = 0, 0, 0
    for _, tr in ipairs(scene:call("findComponents(System.Type)", sdk.typeof("via.Transform")):get_elements()) do
        local go = safe(tr.call, tr, "get_GameObject")
        local name = go and safe(go.call, go, "get_Name")
        if name and name:find("^coop8_self_") and name ~= "coop8_self_weapon" then
            n = n + 1
            local js = tr:call("get_Joints")
            if js and #js:get_elements() > 0 then joints = joints + 1 end
            if go:call("get_DrawSelf") then drawn = drawn + 1 end
        end
    end
    return n, joints, drawn
end
-- the BaseColor of every Hair material on our part named name ({} when none, nil before it has loaded)
local function hair_colours(name)
    for _, tr in ipairs(scene:call("findComponents(System.Type)", sdk.typeof("via.Transform")):get_elements()) do
        local go = safe(tr.call, tr, "get_GameObject")
        if go and safe(go.call, go, "get_Name") == name then
            local m = safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.render.Mesh"))
            if not (m and safe(m.call, m, "get_MaterialReady")) then return nil end
            local out = {}
            for i = 0, (safe(m.call, m, "get_MaterialNum") or 0) - 1 do
                if (safe(m.call, m, "getMaterialName", i) or ""):find("Hair") then
                    for k = 0, (safe(m.call, m, "getMaterialVariableNum", i) or 0) - 1 do
                        if safe(m.call, m, "getMaterialVariableName", i, k) == "BaseColor" then out[#out + 1] = safe(m.call, m, "getMaterialFloat4", i, k) end
                    end
                end
            end
            return out
        end
    end
end
-- Rose's hair coloured on our own body too (dirty blonde: her hair material has no colour of its own, owner 2026-11-30)
local function rose_hair_ok()
    local cols = hair_colours("coop8_self_ch01_6040_hair")
    if not cols or #cols == 0 then return false end
    for _, v in ipairs(cols) do
        if not (v and math.abs(v.x - 0.70) < 0.01 and math.abs(v.y - 0.53) < 0.01 and math.abs(v.z - 0.36) < 0.01) then return false end
    end
    return true
end
local ME = { t = os.clock(), phase = 1, before = coop8_my_look or "ethan", notes = {}, ok = true }
TLSF = ME
coop8_set_look("rose")
re.on_frame(function()
    if TLSF ~= ME or ME.result then return end
    local now = os.clock()
    local st = coop8_ghost_self_state()
    local n, joints, drawn = self_parts()
    local off = 0
    for _, m in ipairs(ethan_meshes()) do if safe(m.call, m, "get_Enabled") == false then off = off + 1 end end
    local done, note
    if ME.phase == 1 then
        local want = #coop8_look_by_key("rose").parts
        local hair = rose_hair_ok()
        if st.key == "rose" and n == want and joints == want and drawn == want and off > 0 and hair then
            done, note = true, string.format("rose: %d parts, %d with joints, %d drawn, %d Ethan meshes off, her hair coloured", n, joints, drawn, off)
        elseif now - ME.t > 12 then
            done, note = false, string.format("rose: not in 12 s (key %s, %d parts, %d with joints, %d drawn, %d off, hair coloured %s)", tostring(st.key), n, joints, drawn, off, tostring(hair))
        end
    else
        if st.key == nil and n == 0 and off == 0 then
            done, note = true, "ethan: no parts left, every Ethan mesh on"
        elseif now - ME.t > 6 then
            done, note = false, string.format("ethan: not in 6 s (key %s, %d parts, %d off)", tostring(st.key), n, off)
        end
    end
    if done == nil then return end
    ME.notes[#ME.notes + 1] = note
    ME.ok = ME.ok and done
    if ME.phase == 1 then
        ME.phase, ME.t = 2, now
        coop8_set_look("ethan")
        return
    end
    coop8_set_look(ME.before)
    ME.result = (ME.ok and "PASS " or "FAIL ") .. table.concat(ME.notes, " | ")
end)
return "running: we pick rose, then ethan"
