-- coop8_lift.lua: village-coop, lifts taken together (2026-12-22, bots: a lift only ran in the game of the player who pressed its button;
-- the friend standing beside them stayed behind and saw them rise through the ceiling).
-- A lift is an object "PropsElevatorController" (app.PropsElevatorControllerParam): its car (ElvGameObject) and, for each place it goes,
-- a button in the car. A pressed button's tree goes InteractCheck -> InteractEnd, and the lift's own trees do the rest from that: doors,
-- ride, lights, and the story step at the top. So a press is shared as just that state, and only between players who stand in the car: a
-- lift that left without you could leave you behind for good, so then yours stays where it is, for your own ride.
--   lift <lift's id> <place>      a player pressed the button for <place> in their car (id: "<name>@<x,y,z>", the lift's own object
--                                 doesn't move, only its car does)
-- Pure:
--   coop8_lift_inside(dx, dy, dz)             a player there from the car's middle: in it?
--   coop8_lift_takes(node, inside, in_play)   a friend's press: ours too?
local GEN = (coop8_lift_gen or 0) + 1
coop8_lift_gen = GEN
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local ref_log = log
local function log(msg) if ref_log then pcall(ref_log.info, "[coop8_lift] " .. tostring(msg)) end end
local PRESSED, FREE = "InteractEnd", "InteractCheck"
local WIDE, LOW, HIGH = 1.6, -0.6, 2.4                -- m from the car's middle, on its floor (Rose's two lifts: about 2 m wide)
coop8_lift = { sent = 0, taken = 0 }
local L = coop8_lift

function coop8_lift_inside(dx, dy, dz)
    return math.abs(dx) <= WIDE and math.abs(dz) <= WIDE and dy >= LOW and dy <= HIGH
end
function coop8_lift_takes(node, inside, in_play) return in_play == true and inside == true and node == FREE end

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
    local car = c:get_field("ElvGameObject")
    if not me or not car then return false end
    local a, b = me:call("get_Transform"):call("get_Position"), car:call("get_Transform"):call("get_Position")
    return coop8_lift_inside(a.x - b.x, a.y - b.y, a.z - b.z)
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
coop8_event_handlers = coop8_event_handlers or {}
coop8_event_handlers[#coop8_event_handlers + 1] = function(text)
    if coop8_lift_gen ~= GEN then return end
    local id, place = tostring(text):match("^lift (%S+) (%S+)$")
    if not id then return end
    local c = ready() and lifts()[id]
    if not c then return end
    for _, u in ipairs(coop8_elements(c:get_field("PropsElevatorDestRefUnitList")) or {}) do
        if tostring(u:get_field("DestFsmName")) == place then
            local bt, node = button(u)
            local inside = safe(we_are_in, c) == true
            if not bt or not coop8_lift_takes(node, inside, true) then
                log("a friend's lift to " .. place .. ": ours stays (" .. (inside and "its button is at " .. tostring(node) or "we're not in it") .. ")")
                return
            end
            local ok = pcall(bt.call, bt, "setCurrentNode(System.String, System.UInt32, via.behaviortree.SetNodeInfo)", PRESSED, 0, nil)
            L.taken = L.taken + 1
            log("a friend's lift to " .. place .. ": ours goes with it, ok=" .. tostring(ok))
            return
        end
    end
end
log("loaded (generation " .. GEN .. ")")
