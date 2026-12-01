-- t_self_guns.lua (dev test, a third-person game): our own real guns while we are a character, in third person
-- (coop8_weapons.lua move_mine; owner 2026-11-30: "he is using his weapon kits not the guns I actually have"). Our
-- handgun is put in hand (the bots' requestUseItem), so a long gun stays stowed. Picking Chris (coat): the game's own
-- model of the gun in hand stays on (our character's body follows our player's joints: it is in his hand) and no
-- model of ours is drawn; our stowed long gun is drawn on our back as itself (a model of ours with the stowed gun's
-- mesh) and the game's model of it is off. Picking Ethan: no model of ours drawn. The pick from before is put back.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
if not (coop8_ghost_self_state and coop8_set_look and coop8_look_by_key and B and B.player) then return "FAIL: no self functions" end
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local LONGS = { "shotgun", "machinegun", "sniperrifle", "grenadelauncher" }
local function mesh_of(go)
    local m = go and safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.render.Mesh"))
    local r = m and safe(m.call, m, "getMesh")
    local p = r and safe(r.call, r, "get_ResourcePath")
    return m, p and p:gsub("%.mesh$", ""):lower() or nil
end
local function updater()
    for _, c in ipairs(B.player():call("get_Components"):get_elements()) do
        if c:get_type_definition():get_full_name():find("^app.PlayerUpdater") then return c end
    end
end
local function held_go()
    local u = updater()
    local w = u and safe(function() return u:call("get_playerGun"):call("get_equipWeaponObject") end)
    return w and safe(w.get_field, w, "<owner>k__BackingField")
end
-- our guns in the inventory: { item, go, path, long }
local function our_guns()
    local out = {}
    local inv = sdk.get_managed_singleton("app.InventoryManager"):call("get_activeInventory")
    local items = inv:call("get_items")
    for i = 0, items:call("get_Count") - 1 do
        local it = items:call("get_Item", i)
        if safe(function() return it:get_type_definition():get_name() end) == "WeaponGunCore" then
            local go = safe(it.get_field, it, "<owner>k__BackingField")
            local _, p = mesh_of(go)
            local long = false
            for _, k in ipairs(LONGS) do if p and p:find(k, 1, true) then long = true end end
            if p then out[#out + 1] = { item = it, go = go, path = p, long = long } end
        end
    end
    return out
end
local guns = our_guns()
local hand, stowed = nil, nil
for _, g in ipairs(guns) do
    if not g.long and not hand then hand = g end
    if g.long and not stowed then stowed = g end
end
if not hand then return "SKIP: no handgun in our inventory" end
if not stowed then return "SKIP: no long gun in our inventory (nothing to stow)" end
-- a third-person game: our player is the third-person Ethan (his meshes on our player's children, as t_look_self)
local tps = false
local function walk(tr, d)
    if d > 3 or tps then return end
    local m = mesh_of(safe(tr.call, tr, "get_GameObject"))
    local p = m and safe(function() return m:call("getMesh"):call("get_ResourcePath") end)
    if p and p:find("_GE/Character/Ch/ch01/1200/", 1, true) then tps = true return end
    local ch = safe(tr.call, tr, "get_Child")
    while ch do walk(ch, d + 1) ch = safe(ch.call, ch, "get_Next") end
end
walk(B.player():call("get_Transform"), 0)
if not tps then return "SKIP: not a third-person game (our player isn't the third-person Ethan)" end
local function our_models()
    local list = {}
    for _, tr in ipairs(scene:call("findComponents(System.Type)", sdk.typeof("via.Transform")):get_elements()) do
        local go = safe(tr.call, tr, "get_GameObject")
        if go and safe(go.call, go, "get_Name") == "coop8_self_weapon" and safe(go.call, go, "get_DrawSelf") == true then
            local _, p = mesh_of(go)
            list[#list + 1] = p or "?"
        end
    end
    return list
end
local ME = { t = os.clock(), phase = 0, before = coop8_my_look or "ethan", notes = {}, ok = true }
TSG = ME
pcall(function() updater():call("get_playerWeaponChange"):call("requestUseItem", hand.item, false, false) end)
re.on_frame(function()
    if TSG ~= ME or ME.result then return end
    local now = os.clock()
    if ME.phase == 0 then
        -- the handgun in hand first, then pick Chris
        local hgo = held_go()
        if hgo and hgo:get_address() == hand.go:get_address() then ME.phase, ME.t = 1, now coop8_set_look("chris_coat") return end
        if now - ME.t > 10 then ME.result = "FAIL the handgun didn't come into hand in 10 s" end
        return
    end
    local st = coop8_ghost_self_state()
    local hm = mesh_of(held_go())
    local hand_on = hm ~= nil and safe(hm.call, hm, "get_Enabled") ~= false
    local sm = mesh_of(stowed.go)
    local stowed_on = sm ~= nil and safe(sm.call, sm, "get_Enabled") ~= false
    local models = our_models()
    local done, note
    -- (each state has to stay for 2 s: a model swapped in once its file has loaded shows up within that)
    local function held(cond)
        if not cond then ME.since = nil return false end
        ME.since = ME.since or now
        return now - ME.since >= 2
    end
    if ME.phase == 1 then
        if held(st.key == "chris_coat" and st.shown and hand_on and not stowed_on and #models == 1 and models[1] == stowed.path) then
            done, note = true, "chris_coat: the game's handgun on in hand, our stowed " .. stowed.path:gsub("^.*/", "") .. " on the back, the game's stowed model off"
        elseif now - ME.t > 15 then
            done, note = false, string.format("chris_coat: not in 15 s (key %s shown %s, game's gun in hand on %s, game's stowed on %s, our models: %s)",
                tostring(st.key), tostring(st.shown), tostring(hand_on), tostring(stowed_on), #models > 0 and table.concat(models, ", ") or "none")
        end
    else
        if held(st.key == nil and hand_on and #models == 0) then
            done, note = true, "ethan: no model of ours drawn, the game's handgun on"
        elseif now - ME.t > 8 then
            done, note = false, string.format("ethan: not in 8 s (key %s, game's gun on %s, our models: %s)", tostring(st.key), tostring(hand_on),
                #models > 0 and table.concat(models, ", ") or "none")
        end
    end
    if done == nil then return end
    ME.notes[#ME.notes + 1] = note
    ME.ok = ME.ok and done
    if ME.phase == 1 then
        ME.phase, ME.t, ME.since = 2, now, nil
        coop8_set_look("ethan")
        return
    end
    coop8_set_look(ME.before)
    ME.result = (ME.ok and "PASS " or "FAIL ") .. table.concat(ME.notes, " | ")
end)
return "running: handgun in hand, we pick chris_coat, then ethan"
