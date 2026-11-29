-- t_useslot.lua (dev test): a crest the friend placed in the crest gate (sm80_075_TempleGate_00_3KeyLock) is placed
-- here too: the slot's own tree on Success, its picture (relief) drawn, and - with every slot placed - the gate opens
-- by its own flow here: motion state Open -> Open_PE and its colliders switched (0 off, 3 and 4 on), so it can be
-- walked through. Playtest 2026-11-29: the gate opened for the owner but the crests didn't show and he couldn't pass;
-- bots: the friend's "Open" played the gate's clip only (collider 0, the shut gate's blocker, stayed on; walk test:
-- blocked), while the slots on Success ran the game's own opening (walk test: through).
--   useslot <slot id>          id = "<gate>@<gate's x,y,z>/<the slot's parent>" (CheckTemplateGate_ItemPosC)
--   prog <prop id> <n>         a crest picture's progress (1 = placed); id = "<gate>@<gate's x,y,z>/<picture>"
-- (the slots and pictures sit on the gate's doors and move when it opens: their own positions can't be in the id)
-- US_SLOT (default "C") = the slot the friend placed. The other two must be placed here already.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local gate = scene:call("findGameObject(System.String)", "sm80_075_TempleGate_00_3KeyLock")
if not gate then return "SKIP: no crest gate here" end
local letter = US_SLOT or "C"
local slot, relief
local others_placed = true
local ch = gate:call("get_Transform"):call("get_Child")
while ch do
    local g = ch:call("get_GameObject")
    local n = g:call("get_Name")
    local L = n:match("^CheckTemplateGate_ItemPos(%u)$")
    if L then
        local gc = g:call("get_Transform"):call("get_Child")
        while gc do
            local gg = gc:call("get_GameObject")
            if gg:call("get_Name") == "ItemUseCheck" then
                local bt = gg:call("getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))
                if L == letter then slot = { go = gg, bt = bt, parent = n }
                elseif safe(bt.call, bt, "getCurrentNodeName", 0) ~= "Success" then others_placed = false end
            end
            gc = gc:call("get_Next")
        end
    elseif n:match("Relief" .. letter .. "_") then relief = g end
    ch = ch:call("get_Next")
end
if not slot or not relief then return "SKIP: slot / picture " .. letter .. " not found" end
if not others_placed then return "SKIP setup: the other two slots must be placed here first" end
if safe(slot.bt.call, slot.bt, "getCurrentNodeName", 0) == "Success" then return "SKIP setup: slot " .. letter .. " is placed already" end
local gp = gate:call("get_Transform"):call("get_Position")
local anchor = string.format("sm80_075_TempleGate_00_3KeyLock@%.1f,%.1f,%.1f", gp.x, gp.y, gp.z)
local slot_id = anchor .. "/" .. slot.parent
local relief_id = anchor .. "/" .. relief:call("get_Name")
for _, h in ipairs(coop8_event_handlers) do pcall(h, "useslot " .. slot_id) pcall(h, "prog " .. relief_id .. " 1") end
local fsm = gate:call("getComponent(System.Type)", sdk.typeof("via.motion.MotionFsm2"))
local cols = gate:call("getComponent(System.Type)", sdk.typeof("via.physics.Colliders"))
local ME = { t0 = os.clock() }
TUS = ME
re.on_frame(function()
    if TUS ~= ME or ME.result then return end
    if os.clock() - ME.t0 < 16 then return end
    local node = safe(slot.bt.call, slot.bt, "getCurrentNodeName", 0)
    local pc = relief:call("getComponent(System.Type)", sdk.typeof("app.PropsConfigure"))
    local st = pc and safe(pc.call, pc, "get_status")
    local prog = st and safe(st.get_field, st, "GimmickProgress")
    local drawn = safe(relief.call, relief, "get_DrawSelf")
    local state = fsm and safe(fsm.call, fsm, "getCurrentNodeName", 0)
    local function col(i) local c = safe(cols.call, cols, "getColliders", i) return c and safe(c.call, c, "get_Enabled") end
    local c0, c3, c4 = col(0), col(3), col(4)
    local ok = node == "Success" and prog == 1 and drawn == true and state == "sm80_075_Gimmick_Open_PE" and c0 == false and c3 == true and c4 == true
    ME.result = (ok and "PASS" or "FAIL") .. string.format(" friend's crest %s (%s): slot %s, picture progress %s drawn %s, gate %s, colliders 0=%s 3=%s 4=%s (want Success, 1, true, Open_PE, false, true, true)",
        letter, slot_id, tostring(node), tostring(prog), tostring(drawn), tostring(state), tostring(c0), tostring(c3), tostring(c4))
end)
return "running 16 s: useslot " .. slot_id .. ", prog " .. relief_id .. " 1"
