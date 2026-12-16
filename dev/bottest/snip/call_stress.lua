-- call_stress.lua (dev): one of the mod's game-changing calls, again and again, from where the mod makes it (re.on_frame, or
-- WHERE = "update"). CALL = the job, MAX = how many, GAP = frames between two. CST.n = done so far, CST.bad = refused / threw.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local function all(t) local a = scene:call("findComponents(System.Type)", sdk.typeof(t)) return a and a:get_elements() or {} end
local function me() return sdk.get_managed_singleton("app.PropsManager"):get_field("<Player>k__BackingField") end
local function nm(c) return safe(function() return c:call("get_GameObject"):call("get_Name") end) or "?" end
local J, S = {}, {}
-- items on the ground: a drop asked for and, the next time, its request taken back (put_on_ground, cancel_drop)
J.drop = function()
    if not S.m then
        S.h = all("app.ItemSpawnInfoHolder")[1]
        for _, m in ipairs(S.h:get_type_definition():get_methods()) do if m:get_name() == "RequestEnemyDrop" and m:get_num_params() == 9 then S.m = m end end
        S.slots = {} for _, s in ipairs(all("app.Spawn.ItemSpawnInfo")) do if nm(s):find("_EmDrop_") then S.slots[#S.slots + 1] = s end end
    end
    local p = me():call("get_Transform"):call("get_Position")
    local at, rot = Vector3f.new(p.x, p.y + 0.05, p.z + 1.0), Quaternion.new(1, 0, 0, 0)
    if S.wait then
        for _, s in ipairs(S.slots) do
            if s:call("get_isReserveSpawn") == true then
                s:set_field("IsRequestEnemyDropCancel", true) s:call("cancelRequestOption") s:call("ResetRequestEnemyDropCancel") S.back = (S.back or 0) + 1
            elseif s:call("get_isSpawned") == true then s:call("requestKill", nil) S.killed = (S.killed or 0) + 1 end
        end
        S.wait = nil
    else S.wait = true return S.m:call(S.h, DROP_ID, 1, at, rot, at, rot, false, 0.0, false) ~= nil end
end
-- a pickup the friend took: killed here, then brought out again for the next round
J.pickup = function()
    if not S.l then
        S.l = {} for _, s in ipairs(all("app.Spawn.ItemSpawnInfo")) do if not nm(s):find("_EmDrop_") and safe(s.call, s, "get_isSpawned") == true then S.l[#S.l + 1] = s end end
        S.sp = sdk.find_type_definition("app.Spawn.SpawnStateName"):get_field("Spawn"):get_data(nil) S.i = 0
    end
    S.i = S.i % #S.l + 1
    local s = S.l[S.i]
    if s:call("get_isSpawned") == true then s:call("requestKill", nil) S.killed = (S.killed or 0) + 1 else s:call("requestSpawn", S.sp, nil) S.out = (S.out or 0) + 1 end
end
-- goals: every goal object added and taken away
J.goal = function()
    local om = sdk.get_managed_singleton("app.ObjectiveManager")
    S.l = S.l or all("app.Objective") S.i = (S.i or 0) % #S.l + 1
    if S.added then
        local en = om:call("getEnableObjectives")
        for i = en:call("get_Count") - 1, 0, -1 do om:call("unregisterObjective", en:call("get_Item", i)) S.gone = (S.gone or 0) + 1 end
        S.added = nil
    else S.l[S.i]:call("addObjective()") S.added = true end
end
-- an object of our own with a body's parts, made and destroyed (guns, the friend's body, carried props)
J.object = function()
    if S.go then for _, g in ipairs(S.go) do g:call("destroy", g) end S.go = nil return end
    local create = sdk.find_type_definition("via.GameObject"):get_method("create(System.String, via.Folder)")
    S.go = {}
    for _ = 1, 3 do
        local go = create:call(nil, "cst_object", me():call("get_Folder")):add_ref() safe(go.call, go, ".ctor") go:call("set_DrawSelf", false)
        for _, t in ipairs({ "via.render.Mesh", "via.motion.Motion", "via.render.ComputeSkinning" }) do
            local c = go:call("createComponent(System.Type)", sdk.typeof(t)) if c then c = c:add_ref() safe(c.call, c, ".ctor()") end
        end
        go:call("set_UpdateSelf", true) S.go[#S.go + 1] = go
    end
end
-- the friend's body and gun, the mod's own way: their look changed
J.look = function()
    S.ks = S.ks or { "ethan", "chris_coat", "heisenberg", "rose" } S.i = (S.i or 0) % #S.ks + 1
    for _, h in ipairs(coop8_event_handlers) do pcall(h, "look " .. S.ks[S.i]) end
end
-- does it fit: an item's work made and asked about, not put in (fits). STEP = 1: only made, 2: and filled in, 3 (all): and asked
J.fits = function()
    local inv = sdk.get_managed_singleton("app.InventoryManager"):call("get_activeInventory")
    local w = sdk.create_instance("app.ItemCore.InstanceWork"):add_ref() safe(w.call, w, ".ctor")
    if STEP == 1 then return end
    w:set_field("ItemID", FIT_ID or 1166469749) w:set_field("StackSize", 1)
    if FIT_CAT then w:set_field("ItemCategoryHash", FIT_CAT) end
    if STEP == 2 then return end
    return inv:call("canAddItem", w, false) ~= nil
end
-- a game object of type T made from Lua and dropped. HOW: r = add_ref, p = add_ref_permanent, c = its .ctor, k = kept for good, s = create_instance(T, true)
J.make = function()
    local how = HOW or "rc"
    local o = how:find("s") and sdk.create_instance(T or "app.ItemCore.InstanceWork", true) or sdk.create_instance(T or "app.ItemCore.InstanceWork")
    if not o then error("nothing made") end
    if how:find("r") then o = o:add_ref() end
    if how:find("p") then o = o:add_ref_permanent() end
    if how:find("c") then safe(o.call, o, ".ctor") end
    if how:find("k") then S.keep = S.keep or {} S.keep[#S.keep + 1] = o end
end
-- doors: opened and shut by request
J.door = function()
    S.l = S.l or all("app.DoorBehavior") S.i = (S.i or 0) % #S.l + 1
    local d = S.l[S.i]
    S.N = S.N or sdk.find_type_definition("app.DoorRequestStateChangeNames")
    S.sp = S.sp or sdk.create_instance("app.DoorRequestStateSubParam", true):add_ref()
    S.flip = not S.flip
    S.sp:set_field("Front", true)
    d:call("RequestStateChange", S.N:get_field(S.flip and "RequestOpenState" or "RequestCloseState"):get_data(nil), S.sp)
end
-- enemies: brought out and put back
J.enemy = function()
    if not S.l then
        S.l = {} local T = sdk.find_type_definition("app.Spawn.SpawnStateName") S.sp = T:get_field("Spawn"):get_data(nil)
        for _, s in ipairs(all("app.Spawn.EnemySpawnInfo")) do
            if nm(s):find(ENEMY or "^em1240") and coop8_enemies.appear_of(s) ~= "Inspire" and s:call("get_isSpawned") ~= true and (AGAIN or s:call("get_isCompleted") ~= true) then S.l[#S.l + 1] = s end
        end
        S.i = 0
    end
    if #S.l == 0 then error("no lycan to bring out") end
    local s = S.cur
    if s then if s:call("get_isSpawned") == true then S.seen = S.seen + 1 end s:call("requestKill", nil) S.cur = nil S.killed = (S.killed or 0) + 1 return end
    S.i = S.i % #S.l + 1 S.cur = S.l[S.i]
    S.cur:call("requestSpawn", S.sp, nil) S.seen = S.seen or 0
end
-- a puzzle's / crate's state set: each object's tree put on the state it is in (set_state, use_slot)
J.node = function()
    if not S.l then
        S.l = {}
        for _, b in ipairs(all("via.behaviortree.BehaviorTree")) do
            local n = nm(b):find("^sm%d") and safe(b.call, b, "getCurrentNodeName", 0)
            if n and n ~= "" and safe(b.call, b, "hasNode(System.String)", n) == true then S.l[#S.l + 1] = { b, n } end
        end
        S.trees, S.i = #S.l, 0
    end
    S.i = S.i % #S.l + 1
    S.l[S.i][1]:call("setCurrentNode(System.String, System.UInt32, via.behaviortree.SetNodeInfo)", S.l[S.i][2], 0, nil)
end
-- damage to our player and health set (a shared life, the revive)
J.health = function()
    local dc = nil
    for _, c in ipairs(me():call("get_Components"):get_elements()) do
        local st = safe(c.call, c, "get_playerstatus")
        if st then dc = st:call("get_damageController") break end
    end
    local mx = dc:call("get_maxHealth")
    dc:call("addManualDamage(via.GameObject, System.Single)", me(), 1.0) dc:call("setHealth(System.Single, System.Single)", mx, mx)
end
-- the control, known to crash: an item put in and taken out of the bag outside the inventory's own update
J.bag = function()
    local im = sdk.get_managed_singleton("app.InventoryManager")
    local inv = im:call("get_activeInventory")
    if S.w then
        local l = inv:get_field("items") or inv:call("get_items")
        error("not used")
    end
    im:call("createAndAddItem", 2501715407, 1, 0, 0)
end
CST = { n = 0, bad = 0, max = MAX or 400, gap = GAP or 1, where = WHERE or "frame", f = J[CALL], S = S, err = nil, k = 0 }
local function tick(where)
    local c = CST
    if not c or c.where ~= where or not c.f or c.n >= c.max then return end
    c.k = c.k + 1 if c.k % c.gap ~= 0 then return end
    c.n = c.n + 1
    local ok, r = pcall(c.f)
    if not ok or r == false then c.bad = c.bad + 1 c.err = c.err or tostring(r) end
end
CST_TICK = tick
if not CST_HOOKED then
    CST_HOOKED = true
    re.on_frame(function() CST_TICK("frame") end)
    re.on_application_entry("UpdateBehavior", function() CST_TICK("update") end)
    coop8_bag_jobs.cst = function() CST_TICK("bag") end
end
return CST.f and "go" or "no such job"
