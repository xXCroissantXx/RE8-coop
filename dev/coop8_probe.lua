-- coop8_probe.lua: Resident Evil Village research probe for village-coop. READ-ONLY.
--
-- Molded Together (RE7) is built on app.ObjectManager.PlayerObj, app.PlayerMovement,
-- app.MovementController.warp, the player's Shadow* meshes, its motion bank and
-- app.SaveDataManager. Village is RE Engine too, but its type names are unknown.
-- This script answers "what are they called in RE8?" without changing anything:
--   * it only reads fields and lists method NAMES (it never calls an unknown method,
--     except get_Name / get_Transform / get_Position / get_Rotation / get_Components /
--     get_GameObject, which every RE Engine object has);
--   * it writes three text files to <game>/reframework/data/.
--
-- Outputs:
--   coop8_types.txt       which candidate RE7 types exist in RE8, with their fields and methods
--   coop8_player.txt      the player GameObject found, how, its position and rotation (every 2 s)
--   coop8_components.txt  the player's components and, for each mesh, its draw flags

local function safe(f, ...)
    local ok, r = pcall(f, ...)
    if ok then return r end
    return nil
end

local ref_log = log   -- REFramework's global log table; captured before the local below shadows it
local function log(msg) if ref_log then safe(ref_log.info, "[coop8_probe] " .. tostring(msg)) end end

local function elems(arr)
    if arr == nil then return {} end
    local e = safe(arr.get_elements, arr)
    if e then return e end
    local out = {}
    local n = safe(arr.call, arr, "get_Count") or safe(arr.call, arr, "get_Length") or 0
    for i = 0, n - 1 do out[#out + 1] = safe(arr.call, arr, "get_Item", i) end
    return out
end

-- RE7 names the mod uses, plus guesses for RE8. Every one is only looked up.
local CANDIDATES = {
    -- RE7 originals (coop_dummy.lua / coop_probe.lua)
    "app.ObjectManager", "app.GameManager", "app.SaveDataManager", "app.MenuManager",
    "app.PlayerMovement", "app.MovementController", "app.MotionManager",
    "app.EventActionController", "app.SequenceController", "app.FootEffectController",
    "app.vr.VrManager", "app.Item",
    -- RE8 guesses (unverified; the probe tells us which exist)
    "app.PlayerManager", "app.PlayerCore", "app.PlayerUpdater", "app.PlayerBase",
    "app.PlayerContext", "app.PlayerMotionController", "app.PlayerCameraController",
    "app.CharacterManager", "app.EnemyManager", "app.PropsManager", "app.InventoryManager",
    "app.ChapterManager", "app.GameFlowManager", "app.SceneLoadManager",
    -- second round (2026-11-26, after the first run: no ObjectManager/GameManager/SaveDataManager in RE8)
    "app.PlayerReferenceContainer", "app.PlayerMovementCrouch", "app.SaveManager", "app.SaveLoadManager",
    "app.GameSaveManager", "app.SaveDataController", "app.GamePlayManager", "app.GameSceneManager",
    "app.EventManager", "app.CutsceneManager", "app.TimelineEventManager", "app.MovieManager",
    "app.HIDManager", "app.GimmickManager", "app.DoorManager", "app.CameraManager",
}

local function describe_type(name)
    local td = sdk.find_type_definition(name)
    if td == nil then return name .. ": (not found)" end
    local lines = { name .. ": FOUND  parent=" .. tostring(safe(function() return td:get_parent_type():get_full_name() end)) }
    local single = safe(sdk.get_managed_singleton, name)
    lines[#lines + 1] = "  managed singleton: " .. (single and "yes" or "no")
    for _, f in ipairs(safe(td.get_fields, td) or {}) do
        local fname = safe(f.get_name, f) or "?"
        local ftype = safe(function() return f:get_type():get_full_name() end) or "?"
        local static = safe(f.is_static, f) and " static" or ""
        lines[#lines + 1] = "  field" .. static .. " " .. fname .. " : " .. ftype
    end
    local count = 0
    for _, m in ipairs(safe(td.get_methods, td) or {}) do
        count = count + 1
        if count > 400 then lines[#lines + 1] = "  ... (more methods)"; break end
        lines[#lines + 1] = "  method " .. tostring(safe(m.get_name, m)) .. "/" .. tostring(safe(m.get_num_params, m))
    end
    return table.concat(lines, "\n")
end

local types_written = false
local function write_types()
    local out = {}
    for _, n in ipairs(CANDIDATES) do out[#out + 1] = describe_type(n) end
    fs.write("coop8_types.txt", table.concat(out, "\n\n"))
    types_written = true
    log("wrote coop8_types.txt")
end

-- Ways to find the player, tried in order. All read-only.
local function find_player()
    -- RE8 (first run, 2026-11-26): app.PropsManager is a managed singleton with
    -- "<Player>k__BackingField : via.GameObject".
    local props = safe(sdk.get_managed_singleton, "app.PropsManager")
    local pp = props and (safe(props.get_field, props, "<Player>k__BackingField") or safe(props.call, props, "get_Player"))
    if pp then return pp, "app.PropsManager.Player (RE8 route)" end

    -- Any GameObject carrying app.PlayerMovement (exists in RE8, parent app.PlayerBase).
    local sm = safe(sdk.get_native_singleton, "via.SceneManager")
    local smt = sdk.find_type_definition("via.SceneManager")
    local scene = sm and smt and safe(sdk.call_native_func, sm, smt, "get_CurrentScene")
    local t = safe(sdk.typeof, "app.PlayerMovement")
    local found = scene and t and safe(scene.call, scene, "findComponents(System.Type)", t)
    local fe = elems(found)
    if #fe > 0 then
        local go = safe(fe[1].call, fe[1], "get_GameObject")
        if go then return go, "scene findComponents(app.PlayerMovement) [" .. #fe .. "]" end
    end

    local om =safe(sdk.get_managed_singleton, "app.ObjectManager")
    local p = om and safe(om.get_field, om, "PlayerObj")
    if p then return p, "app.ObjectManager.PlayerObj (RE7 route)" end

    local pm = safe(sdk.get_managed_singleton, "app.PlayerManager")
    if pm then
        for _, fld in ipairs({ "CurrentPlayer", "_CurrentPlayer", "PlayerObj", "_PlayerObj", "Player" }) do
            local v = safe(pm.get_field, pm, fld)
            if v then
                local go = safe(v.call, v, "get_GameObject") or v
                return go, "app.PlayerManager." .. fld
            end
        end
    end

    local td = sdk.find_type_definition("app.ObjectManager")
    local m = td and td:get_method("findObjectsWithTag")
    if m then
        local arr = safe(m.call, m, nil, "Player")
        local e = elems(arr)
        if #e > 0 then return e[1], "app.ObjectManager.findObjectsWithTag(Player) [" .. #e .. "]" end
    end
    return nil, "none"
end

local components_written = false
local function write_components(go)
    local lines = {}
    for _, c in ipairs(elems(safe(go.call, go, "get_Components"))) do
        local tname = safe(function() return c:get_type_definition():get_full_name() end) or "?"
        lines[#lines + 1] = tname
    end
    -- Children (RE7 keeps Shadow* meshes on the player; RE8's body layout is unknown).
    local tr = safe(go.call, go, "get_Transform")
    local child = tr and safe(tr.call, tr, "get_Child")
    local guard = 0
    while child and guard < 200 do
        guard = guard + 1
        local cgo = safe(child.call, child, "get_GameObject")
        local cname = cgo and safe(cgo.call, cgo, "get_Name") or "?"
        local parts = {}
        for _, c in ipairs(elems(cgo and safe(cgo.call, cgo, "get_Components"))) do
            local tn = safe(function() return c:get_type_definition():get_full_name() end) or "?"
            if tn == "via.render.Mesh" then
                tn = tn .. string.format("(DrawDefault=%s ShadowCast=%s)",
                    tostring(safe(c.call, c, "get_DrawDefault")), tostring(safe(c.call, c, "get_DrawShadowCast")))
            end
            parts[#parts + 1] = tn
        end
        lines[#lines + 1] = "child " .. tostring(cname) .. ": " .. table.concat(parts, ", ")
        child = safe(child.call, child, "get_Next")
    end
    if #lines > 0 then
        fs.write("coop8_components.txt", table.concat(lines, "\n"))
        components_written = true
        log("wrote coop8_components.txt (" .. #lines .. " lines)")
    end
end

local last = 0
re.on_frame(function()
    local now = os.clock()
    if now - last < 2.0 then return end
    last = now
    if not types_written then safe(write_types) end

    local player, how = find_player()
    if player == nil then
        fs.write("coop8_player.txt", "no player found (title screen or loading?)\n")
        return
    end
    local name = safe(player.call, player, "get_Name") or "?"
    local tr = safe(player.call, player, "get_Transform")
    local pos = tr and safe(tr.call, tr, "get_Position")
    local rot = tr and safe(tr.call, tr, "get_Rotation")
    fs.write("coop8_player.txt", table.concat({
        "player: " .. tostring(name) .. "  (via " .. how .. ")",
        pos and string.format("pos: %.3f %.3f %.3f", pos.x, pos.y, pos.z) or "pos: ?",
        rot and string.format("rot: %.3f %.3f %.3f %.3f", rot.x, rot.y, rot.z, rot.w) or "rot: ?",
    }, "\n"))
    if not components_written then safe(write_components, player) end
end)

log("loaded (read-only)")
