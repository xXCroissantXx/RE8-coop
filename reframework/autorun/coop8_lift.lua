-- coop8_lift.lua: village-coop, lifts taken together (2026-12-22, bots: a lift only ran in the game of the player who pressed its button;
-- the friend standing beside them stayed behind and saw them rise through the ceiling).
-- A lift is an object "PropsElevatorController" (app.PropsElevatorControllerParam): its car (ElvGameObject) and, for each place it goes,
-- a button in the car. A pressed button's tree goes InteractCheck -> InteractEnd (House Beneviento's: -> PlaySwitchSE), and the lift's own trees do the rest from that: doors,
-- ride, lights, and the story step at the top. So a press is shared as just that state, and only between players who stand in the car: a
-- lift that left without you could leave you behind for good, so then yours stays where it is, for your own ride.
--   lift <lift's id> <place>      a player pressed the button for <place> in their car (id: "<name>@<x,y,z>", the lift's own object
--                                 doesn't move, only its car does)
-- Pure:
--   coop8_lift_inside(dx, dy, dz, turn, box)  a player there from the car's middle: in it? turn, box: the car's, its mesh's walls in its own
--                                             frame (House Beneviento's is turned: one just outside its door counted as in it, 2026-12-30)
--   coop8_lift_find(lifts, id)                the lift of that id; the factory's own object rides along, so its height may differ over there
--   coop8_lift_takes(node, inside, in_play)   a friend's press: ours too?
--   coop8_lift_pressed(nodes)                 the state a press puts that button in (nodes: the names its tree has)
-- The car is each game's own, so its call buttons on the floors and the doors of its shaft are too (2026-12-29, bots at House Beneviento's
-- lift: the story presses the call button in each game by itself, and the friend's "AllOff" for it came while ours was still being pressed:
-- our car never came down, our button stayed off, and we were shut in with the baby; their shaft door opened onto our empty shaft). Only a
-- call button switched on over there is taken, when ours is off and our car stands on another floor (a power switch we share by its end alone).
--   coop8_lift_part_takes(part, ours, theirs, car, place)     a friend's state for it: ours too? part: "button" / "door" / nil (no part of a
--                                                             lift: true); car: the node of the lift's own mover (ElvControl), place: where
--                                                             this button calls it (DestFsmName)
--   coop8_lift_keeps(id, ours, theirs)                        the same for a prop's id "<name>@<x,y,z>" (coop8_gimmicks.lua): true: ours stays
-- House Beneviento's lift leaves the closing of its doors to the escape scene, while its progress is at 2 (PropsElevatorController_Ev04's own
-- CloseStart...Door). A friend who escapes alone takes the story past that scene: our doors never closed, our car never left (same day). Then
-- our press puts the progress back first, and it's a lift like any other.
--   coop8_lift_scene_over(kind, progress, step)               kind: the lift's own class; step: the house's story (c02_3_Main)
-- With both of us in the car, one press before that scene: the friend's lift only waits for the scene (2026-12-30,
-- bots: one rode up, the other stood at the bottom with the doors open). Their press is held till the scene is over here as well.
--   coop8_lift_scene_waits(kind, progress, step)              a friend's press: to be held?
--   coop8_lift_held(age, waits, scene_on, inside, clear, at, place, dead)   a held press, after age s, clear: s since a scene, at: where our
--                                                             car stands (nil: on its way), dead: it was our own press and our button is off, so it can't be made
--                                                             again (then it waits for us to step back in): "wait" / "press" / "drop"
-- Our own press is held the same way: one between the escape's two halves is lost, and with the friend ahead of us in the story the second half
-- didn't move our car any more: at the bottom with its button off, for good (same day). So a held press counts by where the car stands.
--   coop8_lift_at(car)                                        the place it stands at, from its mover's node
--   coop8_lift_goes(node, inside, held, at, place)            a friend's press or a held one: is our button pressed?
--   coop8_lift_own(name, id)                                  for the world check: a lift's own part (never evened out)
local GEN = (coop8_lift_gen or 0) + 1
coop8_lift_gen = GEN
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local ref_log = log
local function log(msg) if ref_log then pcall(ref_log.info, "[coop8_lift] " .. tostring(msg)) end end
local FREE = "InteractCheck"
local WIDE, LOW, HIGH = 1.6, -0.6, 2.4                -- m from the car's middle, on its floor (Rose's two lifts: about 2 m wide)
coop8_lift = { sent = 0, taken = 0 }
local L = coop8_lift

function coop8_lift_inside(dx, dy, dz, turn, box)
    if dy < LOW or dy > HIGH then return false end
    local w, d = box and box.x1 - box.x0 or 0, box and box.z1 - box.z0 or 0
    if not turn or w < 1.2 or d < 1.2 or w > 12 or d > 12 or box.x0 > 0 or box.x1 < 0 or box.z0 > 0 or box.z1 < 0 then      -- (not a car's walls)
        return math.abs(dx) <= WIDE and math.abs(dz) <= WIDE
    end
    local c, s = math.cos(turn), math.sin(turn)
    local x, z = dx * c - dz * s, dx * s + dz * c
    return x >= box.x0 and x <= box.x1 and z >= box.z0 and z <= box.z1
end
function coop8_lift_find(all, id)
    if all[id] then return all[id] end
    local name, x, z = tostring(id):match("^(.-)@(.-),.-,(.+)$")
    for k, c in pairs(all) do
        local n, a, b = k:match("^(.-)@(.-),.-,(.+)$")
        if name and n == name and math.abs(a - x) < 0.3 and math.abs(b - z) < 0.3 then return c end
    end
    return nil
end
function coop8_lift_takes(node, inside, in_play) return in_play == true and inside == true and node == FREE end

function coop8_lift_at(car) return type(car) == "string" and (car:match("^(.+)_End$") or car:match("^(.+)_FromSave$")) or nil end
function coop8_lift_part_takes(part, ours, theirs, car, place)
    if part == nil then return true end
    if part ~= "button" or (theirs ~= FREE and theirs ~= "InteractOn") or ours ~= "AllOff" then return false end
    local at = coop8_lift_at(car)
    return at ~= nil and at ~= place
end

function coop8_lift_goes(node, inside, held, at, place)
    if coop8_lift_takes(node, inside, true) then return true end
    return held and inside == true and at ~= nil and at ~= place
end
function coop8_lift_pressed(nodes) return nodes.InteractEnd and "InteractEnd" or nodes.PlaySwitchSE and "PlaySwitchSE" or nil end
local function lifts()                                -- id -> its parameter; read from the scene each time, nothing kept
    local out = {}
    local sm = sdk.get_native_singleton("via.SceneManager")
    local scene = sm and sdk.call_native_func(sm, sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    local arr = scene and safe(scene.call, scene, "findComponents(System.Type)", sdk.typeof("app.PropsElevatorControllerParam"))
    for _, c in ipairs(coop8_elements(arr) or {}) do
        pcall(function()
            local go = c:call("get_GameObject")
            local p = go:call("get_Transform"):call("get_Position")
            out[string.format("%s@%.1f,%.1f,%.1f", (go:call("get_Name"):gsub("%s", "_")), p.x, p.y, p.z)] = c
        end)
    end
    return out
end
local function button(unit)
    local go = unit:get_field("InnerSwitchInteractGameObject")
    local bt = go and go:call("getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))
    if not bt or bt:call("getTreeCount") == 0 then return nil end
    return bt, tostring(bt:call("getCurrentNodeName", 0))
end
local function we_are_in(c)
    local props = sdk.get_managed_singleton("app.PropsManager")
    local me = props and safe(props.get_field, props, "<Player>k__BackingField")
    local car = c:get_field("ElvGameObject") or c:get_field("InnerDoorGameObject")      -- (the factory's open platform names no car: the thing that rides)
    if not me or not car then return false end
    local ct = car:call("get_Transform")
    local a, b = me:call("get_Transform"):call("get_Position"), ct:call("get_Position")
    local turn, box = nil, nil
    pcall(function()
        local m = car:call("getComponent(System.Type)", sdk.typeof("via.render.Mesh")):call("get_ModelLocalAABB")
        local lo, hi = m:get_field("minpos"), m:get_field("maxpos")
        turn, box = ct:call("get_EulerAngle").y, { x0 = lo.x, x1 = hi.x, z0 = lo.z, z1 = hi.z }
    end)
    return coop8_lift_inside(a.x - b.x, a.y - b.y, a.z - b.z, turn, box)
end
local HOUSE, ESCAPED = "c02_3_Main", 1550              -- the escape is c02_3_Main's step 1500
function coop8_lift_scene_over(kind, progress, step)
    return kind == "app.PropsElevatorController_Ev04" and tonumber(progress) == 2 and (tonumber(step) or 0) >= ESCAPED
end
function coop8_lift_scene_waits(kind, progress, step)
    return kind == "app.PropsElevatorController_Ev04" and tonumber(progress) == 2 and (tonumber(step) or 0) < ESCAPED
end
local HELD_FOR = 120.0                                 -- s
local SCENE_CLEAR = 2.0                                -- s without a scene: the escape is two of them, a moment apart
function coop8_lift_held(age, waits, scene_on, inside, clear, at, place, dead)
    if (age > HELD_FOR and not dead) or (place and at == place) then return "drop" end
    if waits or scene_on or (place and not at) or (clear and clear < SCENE_CLEAR) then return "wait" end
    return inside == true and "press" or dead and "wait" or "drop"
end
-- the friend's press is held (over one of ours, h): our own dead press to the same place stays ours, a press that waits for us to step back in
function coop8_lift_hold(h, id, place, now)
    return { id = id, place = place, t = now, ours = h ~= nil and h.ours == true and h.id == id and h.place == place or nil }
end
local function scene_state(c)                         -- the lift's own class, its progress, the house's story step
    local go = safe(c.call, c, "get_GameObject")
    local conf = go and safe(go.call, go, "getComponent(System.Type)", sdk.typeof("app.PropsConfigure"))
    local ref = conf and safe(conf.get_field, conf, "PropsReference")
    local core = ref and (safe(ref.call, ref, "get_propsCore") or safe(ref.get_field, ref, "<propsCore>k__BackingField"))
    local st = conf and safe(conf.call, conf, "get_status")
    if not core or not st then return nil end
    local flows = coop8_story_flows and safe(coop8_story_flows) or {}
    return core:get_type_definition():get_full_name(), safe(st.get_field, st, "GimmickProgress"), flows[HOUSE], conf
end
local function car_at(c)                               -- the place our car stands at; nil: on its way
    return safe(function()
        return coop8_lift_at(tostring(c:get_field("ElvControlGameObject"):call("getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree")):call("getCurrentNodeName", 0)))
    end)
end
local function own_doors(c)                           -- before a press of ours is worked off (some frames later): see above
    local kind, progress, step, conf = scene_state(c)
    if not coop8_lift_scene_over(kind, progress, step) then return end
    local ok = coop8_check_fix_props ~= nil and coop8_check_fix_props(conf, "GimmickProgress", "0")
    log("the escape is over: the doors close by themselves again, ok=" .. tostring(ok))
end
local PARTS_KEEP = 3.0                                 -- s the parts are known without another look through the scene
local parts, parts_t = {}, -100
local function lift_parts(now)                        -- prop id -> { part, place, the lift's mover }
    if now - parts_t < PARTS_KEEP then return parts end
    parts, parts_t = {}, now
    for _, c in pairs(lifts()) do
        local mover = safe(c.get_field, c, "ElvControlGameObject")
        for _, u in ipairs(coop8_elements(safe(c.get_field, c, "PropsElevatorDestRefUnitList")) or {}) do
            for f, part in pairs({ OuterSwitchInteractGameObject = "button", OuterDoorGameObejct = "door" }) do      -- (the game's own spelling)
                pcall(function()
                    local go = u:get_field(f)
                    if not go then return end
                    local p = go:call("get_Transform"):call("get_Position")
                    parts[string.format("%s@%.1f,%.1f,%.1f", (go:call("get_Name"):gsub("%s", "_")), p.x, p.y, p.z)] =
                        { part = part, place = tostring(u:get_field("DestFsmName")), mover = mover }
                end)
            end
        end
    end
    return parts
end
function coop8_lift_keeps(id, ours, theirs)
    local e = lift_parts(os.clock())[(tostring(id):gsub("#%a$", ""))]
    if not e then return false end
    local car = safe(function()
        if not coop8_alive(e.mover) then return nil end      -- (a load within those seconds)
        local bt = e.mover:call("getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))
        return tostring(bt:call("getCurrentNodeName", 0))
    end)
    return not coop8_lift_part_takes(e.part, ours, theirs, car, e.place)
end
function coop8_lift_own(name, id)
    if name == "PropsElevatorController" or name == "ElvControl" then return true end
    return id ~= nil and lift_parts(os.clock())[id] ~= nil
end
local function ready() return coop8_in_play ~= nil and coop8_in_play() == true end

-- Our player pressed something (coop8_gimmicks.lua's hook on the game's OnSuccessInteract; go: what was pressed): a lift's button, and we're
-- in its car? The friends hear it. (The button itself is at InteractEnd for one frame only: looking for that missed it.)
function coop8_lift_on_press(go)
    if coop8_lift_gen ~= GEN or not go or not ready() then return end
    local a = go:get_address()
    for id, c in pairs(lifts()) do
        for _, u in ipairs(coop8_elements(c:get_field("PropsElevatorDestRefUnitList")) or {}) do
            local b = u:get_field("InnerSwitchInteractGameObject")
            local check = b and b:call("getComponent(System.Type)", sdk.typeof("app.InteractCheckParam"))
            local list = check and check:get_field("InteractObjectList")
            for i = 0, (list and list:call("get_Count") or 0) - 1 do
                local o = list:call("get_Item", i):get_field("InteractObj")
                if o and o:get_address() == a then
                    local kind, progress, step = scene_state(c)
                    -- (our own too: one between the two halves of the escape is lost, with the friend ahead of us in the story)
                    L.held = coop8_lift_scene_waits(kind, progress, step) and { id = id, place = tostring(u:get_field("DestFsmName")), t = os.clock(), ours = true } or nil
                    pcall(own_doors, c)
                    if we_are_in(c) and coop8_send_event then
                        coop8_send_event("lift " .. id .. " " .. tostring(u:get_field("DestFsmName")))
                        L.sent = L.sent + 1
                    end
                    return
                end
            end
        end
    end
end

if coop8_ev_words then coop8_ev_words(coop8_ev_any, "lift") end
local function friends_press(c, place, held)
    for _, u in ipairs(coop8_elements(c:get_field("PropsElevatorDestRefUnitList")) or {}) do
        if tostring(u:get_field("DestFsmName")) == place then
            local bt, node = button(u)
            local inside = safe(we_are_in, c) == true
            if not bt or not coop8_lift_goes(node, inside, held, held and car_at(c), place) then
                log("a friend's lift to " .. place .. ": ours stays (" .. (inside and "its button is at " .. tostring(node) or "we're not in it") .. ")")
                return
            end
            local nodes = {}
            pcall(function() for _, nd in ipairs(bt:get_tree(0):get_tree_object():get_nodes()) do nodes[tostring(nd:get_name())] = true end end)
            local to = coop8_lift_pressed(nodes)
            local ok = to ~= nil and pcall(bt.call, bt, "setCurrentNode(System.String, System.UInt32, via.behaviortree.SetNodeInfo)", to, 0, nil)
            L.taken = L.taken + 1
            log((held == "ours" and "our press for " or "a friend's lift to ") .. place .. ": ours goes " .. (held == "ours" and "now" or "with it") .. " (" .. tostring(to) .. "), ok=" .. tostring(ok))
            return
        end
    end
end
coop8_event_handlers = coop8_event_handlers or {}
coop8_event_handlers[#coop8_event_handlers + 1] = function(text)
    if coop8_lift_gen ~= GEN then return end
    local id, place = tostring(text):match("^lift (%S+) (%S+)$")
    if not id then return end
    local c = ready() and coop8_lift_find(lifts(), id)
    if not c then return end
    local kind, progress, step = scene_state(c)
    -- (before the escape also from just outside: its scene puts us both in the car)
    if coop8_lift_scene_waits(kind, progress, step) or (coop8_lift_scene_over(kind, progress, step) and safe(we_are_in, c)) then
        L.held = coop8_lift_hold(L.held, id, place, os.clock())
        log("a friend's lift to " .. place .. ": ours goes with it once the scene is over")
        return
    end
    friends_press(c, place)
end
coop8_world_jump_listeners = coop8_world_jump_listeners or {}
coop8_world_jump_listeners.lift = function() if coop8_lift_gen == GEN then L.held = nil end end      -- (a press of the old world)
local held_t = 0
re.on_pre_application_entry("UpdateBehavior", function()
    local h = L.held
    if not h or coop8_lift_gen ~= GEN then return end
    local now = os.clock()
    if now - held_t < (now - h.t > HELD_FOR and 3.0 or 0.5) then return end      -- (our own dead press waits as long as it takes)
    held_t = now
    local ok, err = pcall(function()
        local c = ready() and coop8_lift_find(lifts(), h.id)
        local waits, on, at, dead = true, true, nil, nil
        if c then
            local kind, progress, step = scene_state(c)
            on = coop8_event_running ~= nil and coop8_event_running(now) == true
            -- (the doors first, the press at a later look, when their progress is the lift's own again)
            local doors = coop8_lift_scene_over(kind, progress, step)
            if on or coop8_lift_scene_waits(kind, progress, step) then h.clear = nil else h.clear = h.clear or now end
            at = car_at(c)
            if doors and at and at ~= h.place and h.clear and now - h.clear >= SCENE_CLEAR then own_doors(c) end
            for _, u in ipairs(coop8_elements(c:get_field("PropsElevatorDestRefUnitList")) or {}) do
                if tostring(u:get_field("DestFsmName")) == h.place then
                    local bt, node = button(u)
                    dead = h.ours and bt ~= nil and node ~= FREE      -- (a friend's: our own call for the car makes our button live again)
                end
            end
            waits = doors or coop8_lift_scene_waits(kind, progress, step)
        end
        local what = coop8_lift_held(now - h.t, waits, on, c and not waits and not on and we_are_in(c), h.clear and now - h.clear, at, h.place, dead)
        if what == "wait" then return end
        L.held = nil
        if what == "press" then friends_press(c, h.place, h.ours and "ours" or true) elseif at ~= h.place then log("a friend's lift to " .. h.place .. ": ours stays (we left it, or no scene came)") end
    end)
    if not ok then L.held = nil log("held press: " .. tostring(err)) end
end)
log("loaded (generation " .. GEN .. ")")
