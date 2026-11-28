-- story_lib.lua (bot harness, dev only): SR.snap() = one snapshot of what the runner compares between the two
-- games, as "kind\tkey\tvalue" lines. Modelled on Molded Together's RE7 story_lib.lua (SR.snap). Read-only.
_G.SR = _G.SR or {}
local SR = _G.SR
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local function pos_key(go)
    local p = safe(function() return go:call("get_Transform"):call("get_Position") end)
    return p and string.format("@%.1f,%.1f,%.1f", p.x, p.y, p.z) or "@?"
end
local function tname(c) return (safe(function() return c:get_type_definition():get_full_name() end) or "?"):gsub("^app%.", "") end
function SR.snap()
    local L = {}
    local function add(kind, key, val) L[#L + 1] = kind .. "\t" .. key .. "\t" .. tostring(val) end
    local me = B.player()
    if me then
        local p = me:call("get_Transform"):call("get_Position")
        add("player", "pos", string.format("%.1f %.1f %.1f", p.x, p.y, p.z))
    else add("player", "pos", "none") end
    local gem = B.find_all("app.GameEventManager")[1]
    add("run", "event", gem and safe(gem.call, gem, "isRunningEvent(System.Boolean)", false))
    local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
    add("run", "transition", stm and safe(stm.call, stm, "get_isRunningTransition"))
    add("run", "chapter", stm and safe(stm.call, stm, "get_CurrentChapter"))
    for _, c in ipairs(B.find_all("app.GameEventSetting")) do
        local n = tostring(c:call("get_GameObject"):call("get_Name"))
        if n:match("^c%d+e%d+") then add("scene", n, "loaded") end
    end
    for _, tn in ipairs({ "app.DoorBehavior", "app.DoorDoubleBehavior" }) do
        for _, c in ipairs(B.find_all(tn)) do
            local go = c:call("get_GameObject")
            add("door", tostring(go:call("get_Name")) .. pos_key(go), string.format("state=%s front=%s angle=%.0f",
                tostring(safe(c.get_field, c, "DoorState")), tostring(safe(c.get_field, c, "IsOpenFront")), tonumber(safe(c.get_field, c, "NowAngle") or 0) or 0))
        end
    end
    -- every interactable: how often it was started / finished, and whether its object is on
    local seen = {}
    for _, c in ipairs(B.find_all("via.Behavior")) do
        local t = tname(c)
        if t:find("^Interact") and not t:find("Param") and not t:find("Manager") and not t:find("Setting") and not t:find("IconHolder") then
            local s, e = safe(c.get_field, c, "InteractedStartNum"), safe(c.get_field, c, "InteractedEndNum")
            if s ~= nil then
                local go = c:call("get_GameObject")
                local key = t .. ":" .. tostring(go:call("get_Name")) .. pos_key(go)
                local n = (seen[key] or 0) + 1
                seen[key] = n
                add("interact", key .. (n > 1 and ("#" .. n) or ""), string.format("start=%s end=%s on=%s draw=%s", tostring(s), tostring(e),
                    tostring(safe(c.call, c, "get_Enabled")), tostring(safe(go.call, go, "get_DrawSelf"))))
            end
        end
    end
    local om = sdk.get_managed_singleton("app.ObjectiveManager")
    local en = om and safe(om.call, om, "getEnableObjectives")
    add("objective", "enabled", en and (safe(en.call, en, "get_Count") or safe(en.get_size, en)))
    for k, v in pairs((coop8_story_flows and coop8_story_flows()) or {}) do add("flow", k, v) end
    for k, v in pairs((coop8_gimmick_states and coop8_gimmick_states()) or {}) do add("prop", k, v) end
    -- story numbers (app.LevelFlowManager), non-zero ones
    for k, v in pairs((coop8_story_numbers and coop8_story_numbers()) or {}) do if v ~= 0 then add("prog", k, v) end end
    -- objectives switched on, by object name
    for _, c in ipairs(B.find_all("app.Objective")) do
        local go = c:call("get_GameObject")
        local st = {}
        for _, f in ipairs(c:get_type_definition():get_fields()) do
            if not f:is_static() then local v = safe(f.get_data, f, c) if type(v) == "boolean" or type(v) == "number" then st[#st + 1] = f:get_name():gsub("<(.-)>k__BackingField", "%1") .. "=" .. tostring(v) end end
        end
        add("objective", tostring(go:call("get_Name")), table.concat(st, " "))
    end
    -- items placed in the world: which placements are picked up (shared by coop8_items.lua). How many are out at a
    -- moment depends on where each player stands (placements spawn near a player), so that count isn't compared.
    for _, c in ipairs(B.find_all("app.Spawn.ItemSpawnInfo")) do
        local go = c:call("get_GameObject")
        local f = safe(go.call, go, "get_Folder")
        local fname = f and safe(f.call, f, "get_Name") or "?"
        if fname:find("_ItemSet_") and safe(c.call, c, "get_isCompleted") == true then
            add("itemdone", fname .. "/" .. tostring(go:call("get_Name")), "picked")
        end
    end
    for _, c in ipairs(B.find_all("app.EnemyUpdater")) do
        local go = c:call("get_GameObject")
        if safe(go.call, go, "get_DrawSelf") and safe(go.call, go, "get_UpdateSelf") then
            local f = safe(go.call, go, "get_Folder")
            add("enemyobj", tostring(go:call("get_Name")) .. "|" .. tostring(f and safe(f.call, f, "get_Name")), "awake")
        end
    end
    -- every enemy spawn point the mod sees: out / finished / its enemy awake
    for id, l in pairs((coop8_enemies and coop8_enemies.live) or {}) do
        local sp = safe(l.info.call, l.info, "get_isSpawned") == true
        local done = safe(l.info.call, l.info, "get_isCompleted") == true
        local inst = safe(l.info.call, l.info, "get_spawnInstance")
        local aw = inst ~= nil and safe(inst.call, inst, "get_DrawSelf") == true and safe(inst.call, inst, "get_UpdateSelf") == true
        -- finished = finished, whether or not it was out first (2026-11-27 night: "out finished" vs "- finished" was noise)
        if done then add("spawn", id, "finished")
        elseif sp or aw then add("spawn", id, (sp and "out" or "-") .. (aw and " awake" or "")) end
    end
    local awake = 0
    for _, c in ipairs(B.find_all("app.EnemyUpdater")) do
        local go = c:call("get_GameObject")
        if safe(go.call, go, "get_DrawSelf") and safe(go.call, go, "get_UpdateSelf") then awake = awake + 1 end
    end
    add("enemy", "awake", awake)
    return table.concat(L, "\n")
end
-- Recorder: scenes the game asked for since the last take (hook installed once per game run).
SR.log = SR.log or {}
if not SR.hooked then
    SR.hooked = true
    local m = sdk.find_type_definition("app.GameEventManager"):get_method("requestPlayEventImpl")
    sdk.hook(m, function(args)
        local name = safe(function() return sdk.to_managed_object(args[3]):call("ToString") end)
        SR.log[#SR.log + 1] = "event " .. tostring(name)
    end, function(r) return r end)
    local om = sdk.find_type_definition("app.ObjectiveManager")
    local rm = om and om:get_method("registerObjective")
    if rm then sdk.hook(rm, function(args)
        local o = safe(function() return sdk.to_managed_object(args[3]) end)
        local go = o and safe(o.call, o, "get_GameObject")
        SR.log[#SR.log + 1] = "objective " .. tostring(go and safe(go.call, go, "get_Name") or o and safe(function() return o:get_type_definition():get_full_name() end))
    end, function(r) return r end) end
end
-- The node after a flow's current one (nil at the end), and the game's own "next" for it.
function SR.next_node(flow)
    for _, c in ipairs(B.find_all("app.LevelFlowController")) do
        if c:call("get_GameObject"):call("get_Name") == flow then
            local bt = c:get_field("FSM")
            local cur = bt:call("getCurrentNodeName", 0)
            for _, n in ipairs(bt:get_tree(0):get_tree_object():get_nodes()) do
                if n:get_full_name() == cur then local st = n:get_states() return cur .. " " .. tostring(st[1] and st[1]:get_full_name()) end
            end
            return cur .. " nil"
        end
    end
    return "gone gone"
end
function SR.send_next(flow) sdk.get_managed_singleton("app.LevelFlowManager"):call("sendNextNode", flow) return "sent" end
function SR.take() local t = table.concat(SR.log, "\n") SR.log = {} return t end
return "story lib ready"
