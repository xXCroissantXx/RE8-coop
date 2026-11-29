-- t_crate_live.lua (dev test): crates are pool objects. The game moves a few sm83_015 objects to whichever crate spots
-- are near the player, and a spot it re-fills keeps the object that stood there before: two objects at the same
-- name@position, only one live (GameObject.UpdateSelf true; the stale one's behaviour tree ignores node changes).
-- Seen in bot B 2026-11-29: sm83_015 at -50.4,-44.5,157.7 and at -43.1,-41.3,148.6 each had a live and a stale object.
-- The playtest logs had every crate message arrive and "broken here too ... ok=true", yet the crate stayed whole.
--   CL_MODE "send": our break of the live object (straight on its tree, as the knife does) is sent ("crate <id>").
--   CL_MODE "recv": the friend's "crate <id>" breaks the live object here the way the knife does: its tree on Broken
--   AND the game's own break run (PropsConfigure status Broken / GimmickSuccess, set by PropsOrder.PropsBreakSet /
--   PropsSuccessGimmickSet). The tree alone left the crate looking whole and its spot unfinished, so the game put a
--   whole crate back there later (bot B 2026-11-29: knife break traced, spot PropsSpawnInfo_ItemBoxNormal_V_011).
-- Needs a spot with one live object at Init and at least one stale object (else "SKIP setup"); CL_ANY = true takes a
-- spot with no stale object too (the playtest's tutorial crate: the tree was set on the live crate, which stayed whole).
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local ID, MODE = CL_ID, CL_MODE
local function at_spot()
    local live, stale = {}, {}
    for _, c in ipairs(scene:call("findComponents(System.Type)", sdk.typeof("app.PropsBreakItemBoxParam")):get_elements()) do
        local go = c:call("get_GameObject")
        local p = go:call("get_Transform"):call("get_Position")
        if string.format("%s@%.1f,%.1f,%.1f", go:call("get_Name"), p.x, p.y, p.z) == ID then
            local o = { go = go, bt = go:call("getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree")) }
            if go:call("get_UpdateSelf") then live[#live + 1] = o else stale[#stale + 1] = o end
        end
    end
    return live, stale
end
local live, stale = at_spot()
if #live ~= 1 or (#stale < 1 and not CL_ANY) then return string.format("SKIP setup: %d live, %d stale objects at %s", #live, #stale, ID) end
local L = live[1]
if safe(L.bt.call, L.bt, "getCurrentNodeName", 0) ~= "Init" then return "SKIP setup: the live crate at " .. ID .. " isn't whole" end
local ME = { t0 = os.clock(), sent = false }
TCL = ME
local orig = coop8_send_event
if MODE == "send" then
    coop8_send_event = function(t) if t == "crate " .. ID then ME.sent = true end return orig(t) end
    pcall(L.bt.call, L.bt, "setCurrentNode(System.String, System.UInt32, via.behaviortree.SetNodeInfo)", "Broken", 0, nil)
else
    for _, h in ipairs(coop8_event_handlers) do pcall(h, "crate " .. ID) end
end
re.on_frame(function()
    if TCL ~= ME or ME.result then return end
    if os.clock() - ME.t0 < 3.0 then return end
    if MODE == "send" then coop8_send_event = orig end
    local node = safe(L.bt.call, L.bt, "getCurrentNodeName", 0)
    if MODE == "send" then
        ME.result = ((ME.sent and node == "Broken") and "PASS" or "FAIL") .. string.format(" %s: live crate broken here (node %s), sent to the friend: %s (want Broken, true; %d stale object(s) there)", ID, tostring(node), tostring(ME.sent), #stale)
    else
        local pc = L.go:call("getComponent(System.Type)", sdk.typeof("app.PropsConfigure"))
        local st = pc and safe(pc.call, pc, "get_status")
        local broken = st and safe(st.get_field, st, "Broken")
        local success = st and safe(st.get_field, st, "GimmickSuccess")
        -- what the player sees (a knifed crate, bot B): the box's mesh (child "<name>_PhysicsWoodbox_00_Break") off,
        -- its "Break_After" pieces drawn. A tree-only "break" left the box drawn and no pieces.
        local box_on, pieces_on
        pcall(function()
            local ch = L.go:call("get_Transform"):call("get_Child")
            while ch do
                local g = ch:call("get_GameObject")
                local mesh = safe(g.call, g, "getComponent(System.Type)", sdk.typeof("via.render.Mesh"))
                if g:call("get_Name"):find("_Break$") and mesh then
                    box_on = safe(mesh.call, mesh, "get_Enabled")
                    local gc = g:call("get_Transform"):call("get_Child")
                    while gc do
                        local gg = gc:call("get_GameObject")
                        if gg:call("get_Name") == "Break_After" then pieces_on = safe(gg.call, gg, "get_DrawSelf") end
                        gc = gc:call("get_Next")
                    end
                end
                ch = ch:call("get_Next")
            end
        end)
        ME.result = ((node == "Broken" and broken == true and success == true and box_on == false and pieces_on == true) and "PASS" or "FAIL") ..
            string.format(" %s: after the friend's break the live crate here: tree %s, game's status Broken=%s GimmickSuccess=%s, whole box drawn=%s, pieces drawn=%s (want Broken, true, true, false, true; %d stale object(s) there)",
                ID, tostring(node), tostring(broken), tostring(success), tostring(box_on), tostring(pieces_on), #stale)
    end
end)
return "running 3 s: " .. MODE .. " on " .. ID .. string.format(" (1 live, %d stale)", #stale)
