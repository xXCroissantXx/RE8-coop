-- t_slot_event_rules.lua (dev test, pure): an item slot whose use is an event with the player in it - the village's
-- bolt-cutter gate, sm81_154_FenceGate_00_DoubleDoor_CutOpen/Fsm_KeyUse: Success plays the cut with the player, End
-- hides the chain - isn't used in the friend's game the way a crest slot is (its Success would take the friend's own
-- player to the gate). The friend is told when it ends, and ends theirs (owner 2026-12-21: "it still showed the chain on
-- the gate when I cut it but he could still open it").
local decide, slot_id = coop8_gimmicks_slot_decide, coop8_gimmicks_slot_id
if not decide then return "FAIL coop8_gimmicks_slot_decide missing" end
if not slot_id then return "FAIL coop8_gimmicks_slot_id missing" end
local out, bad = {}, 0
local function check(what, got, want)
    if got ~= want then bad = bad + 1 end
    out[#out + 1] = string.format("%s %s: %s (want %s)", got == want and "PASS" or "FAIL", what, tostring(got), tostring(want))
end
-- decide(event, was, node, applied_here, settled)
check("a crest slot used here", decide(false, "ItemUseCheck", "Success", false, true), "use")
check("a crest slot, the friend's use applied here", decide(false, "ItemUseCheck", "Success", true, true), nil)
check("a crest slot, not settled", decide(false, "ItemUseCheck", "Success", false, false), nil)
check("a crest slot seen first at Success (a load)", decide(false, nil, "Success", false, true), nil)
check("a crest slot from Init (a load)", decide(false, "Init", "Success", false, true), nil)
-- (2026-12-23, bots: looked at twice a second, a slot goes through Success to End between two looks. The castle's mask statues and
-- the fuse of Beneviento's lift, used by one player, were never told: the lift stayed without its fuse in the other game, the fuse gone.)
check("a free slot's Success isn't told: where it ends is", decide(false, "ItemCheck", "Success", false, true, true), nil)
-- which of a tree's saved states are ends (marks: the names its tree gives the save)
local fin = coop8_gimmicks_slot_fin
if not fin then return "FAIL coop8_gimmicks_slot_fin missing" end
local m = { End = true, EndState = true, SpawnedItem = true, InteractCheck = true, Init = true, FuseSetInteractStart = true, PowerOff = true,
    InitializeElvPowerOff = true, PastInteract = true, PropsPuzzleStart = true, SpringOn = true, InteractCheck_ItemUseAfter = true }
for n, want in pairs({ End = true, EndState = true, SpawnedItem = true, PropsPuzzleStart = true, SpringOn = true, InteractCheck_ItemUseAfter = true,
    InteractCheck = false, Init = false, FuseSetInteractStart = false, PowerOff = false, InitializeElvPowerOff = false, PastInteract = false, ItemUseCheck = false }) do
    check("an end? " .. n, fin(n, m), want)
end
-- ended(event, node, saved, marks, told, free): where our own player's use ended, not told yet (saved: the state the game would save now)
local ended = coop8_gimmicks_slot_ended
if not ended then return "FAIL coop8_gimmicks_slot_ended missing" end
local E = { End = true, InteractCheck = true }
check("a mask or fuse used here", ended(false, "End", "End", E, nil), "End")
check("... told already", ended(false, "End", "End", E, "End"), nil)
check("... still untouched", ended(false, "InteractCheck", "InteractCheck", E, nil), nil)
check("... nothing saved yet", ended(false, "InteractCheck", nil, E, nil), nil)
check("a music box wound: its tree is in the puzzle, its save says so", ended(false, "GimmickActivateCheck", "SpringOn", { SpringOn = true, End = true }, nil, true), "SpringOn")
check("... then solved", ended(false, "End", "End", { SpringOn = true, End = true }, "SpringOn", true), "End")
check("... solved here after the friend wound it", ended(false, "AnimationWait", "End", { SpringOn = true, End = true }, "SpringOn", true), "End")
check("a film shown to its end", ended(false, "CameraPan", "EndState", { EndState = true, PropsPuzzleStart = true }, "PropsPuzzleStart", true), "EndState")
check("no save record: by its node", ended(false, "End", nil, E, nil), "End")
check("a crest slot at Success: told as used", ended(false, "Success", "Success", { Success = true, InteractCheck_ItemUseAfter = true }, nil), nil)
check("... going on from it by itself", ended(false, "InteractCheck_ItemUseAfter", "InteractCheck_ItemUseAfter", { Success = true, InteractCheck_ItemUseAfter = true }, "Success"), nil)
check("... Success never seen", ended(false, "InteractCheck_ItemUseAfter", "InteractCheck_ItemUseAfter", { Success = true, InteractCheck_ItemUseAfter = true }, nil), "InteractCheck_ItemUseAfter")
check("a crank door in its scene: its save says End as it begins", ended(true, "Event", "End", E, nil, true), nil)
check("... its scene over", ended(true, "End", "End", E, nil, true), "End")
-- busy(node, info, bag open): our own player is in the slot's scene, or picks an item for it: the friend's word waits
local busy = coop8_gimmicks_slot_busy
if not busy then return "FAIL coop8_gimmicks_slot_busy missing" end
local C = { scenes = { InteractEvent_CutBandage = true }, opens = { ItemUse = true }, rests = { InteractCheckItem = true }, marks = { SpringOn = true } }
check("cutting the corpse's bandage", busy("InteractEvent_CutBandage", C, false), true)
check("our bag open for it", busy("ItemUse", C, true), true)
check("... shut again, its tree still there", busy("ItemUse", C, false), false)
check("a bag open elsewhere", busy("InteractCheckItem", C, true), false)
check("at rest", busy("InteractCheckItem", C, false), false)
check("our player in its puzzle", busy("CameraPan", C, false, true), true)
check("the same, not ours", busy("CameraPan", C, false, false), false)
check("ours, at rest again", busy("InteractCheckItem", C, false, true), false)
check("ours, at a saved state", busy("SpringOn", C, false, true), false)
check("ours, switched off by the story", busy("InteractOff", C, false, true), false)
-- the molding machine: the word names the tree that makes the part
local part, mold = coop8_gimmicks_slot_part, coop8_gimmicks_slot_mold
if not (part and mold) then return "FAIL coop8_gimmicks_slot_mold missing" end
check("a state alone", select(2, part("SpringOn")), nil)
check("a state with a tree", table.concat({ part("MoldCreateWait+Fsm_ItemGet_02") }, " "), "MoldCreateWait Fsm_ItemGet_02")
check("the tree at work", mold("MoldCreateWait", { Fsm_ItemGet_00 = "End", Fsm_ItemGet_01 = "SetMold" }), "Fsm_ItemGet_01")
check("none at work yet: told later", mold("MoldCreateWait", { Fsm_ItemGet_00 = "Before_MakeItem" }), nil)
check("another slot needs none", mold("SpringOn", {}), false)
-- there(node, info, live): the slot can take the friend's word
local there = coop8_gimmicks_slot_there
if not there then return "FAIL coop8_gimmicks_slot_there missing" end
check("waiting to be used", there("InteractCheck", C, true), true)
check("not set up yet", there("Init", C, true), false)
check("the boat landing waits at Init", there("Init", { rests = { Init = true } }, true), true)
check("our story hasn't switched it on yet", there("InteractCheck", C, false), false)
check("no node yet", there("", C, true), false)
-- again(node, saved, marks, told): a slot used more than once (the factory's molding machine): back at rest, the next use is told again
local again = coop8_gimmicks_slot_again
if not again then return "FAIL coop8_gimmicks_slot_again missing" end
local M = { MoldCreateWait = true, InteractCheck = true }
check("the machine, a mold in it", again("MoldCreateWait", "MoldCreateWait", M, "MoldCreateWait"), false)
check("the machine empty again", again("InteractCheck", "InteractCheck", M, "MoldCreateWait"), true)
check("its tree back, its save not yet", again("InteractCheck", "MoldCreateWait", M, "MoldCreateWait"), false)
check("nothing told", again("InteractCheck", "InteractCheck", M, nil), false)
check("a crest gate's Success", again("InteractCheck_ItemUseAfter", "Success", { Success = true }, "Success"), false)
check("a door unlocked for good", again("End", "End", E, "End"), false)
-- a load or a new game: what was told or set of the slots in the world before is over
do
    local g = coop8_gimmicks
    g.slot_used["test/-"], g.slot_fin["test/-"], g.last_press = 1, "End", { t = 1, x = 0, y = 0, z = 0 }
    coop8_world_forget.gimmicks("mine")
    check("a new world: no slot told", g.slot_fin["test/-"], nil)
    check("... none used by us", g.slot_used["test/-"], nil)
    check("... no press", g.last_press, nil)
end
-- onto(ours, friend's, marks): forward only (ours: what our save says, or its node)
local onto = coop8_gimmicks_slot_onto
if not onto then return "FAIL coop8_gimmicks_slot_onto missing" end
local MB = { SpringOn = true, End = true }
check("onto an untouched slot", onto("InteractCheck", "SpringOn", MB), true)
check("the same already", onto("End", "End", MB), false)
check("a re-sync while we play the wound box", onto("SpringOn", "SpringOn", MB), false)
check("ours is over: not back to the middle", onto("End", "SpringOn", MB), false)
check("ours in the middle, theirs over", onto("SpringOn", "End", MB), true)
check("ours still loading", onto("", "End", MB), true)
local WM = { WindmillStop = true, WindmillStopCheck = true, End = true, ZiplineEnd = true }      -- (the reservoir's first windmill)
check("the windmill stopped: its crank taken back", onto("WindmillStop", "WindmillStopCheck", WM), true)
check("the windmill over, then its zip line", onto("End", "ZiplineEnd", WM), true)
check("... not back from it", onto("ZiplineEnd", "End", WM), false)
-- what a prop with an item slot of its own (the four flasks' pedestal) shares: only what a use did, never the bag or a message
local carry = coop8_gimmicks_slot_carry
if not carry then return "FAIL coop8_gimmicks_slot_carry missing" end
check("a flask placed", carry({ "FsmStateSet", "PropsProgressAdd", "FsmStateCheck" }), true)
check("its end, saved", carry({ "ActivateCommonObject", "PropsSaveStateMarkerAction" }), true)
check("the bag open", carry({ "ItemUseCheckKeyItem" }), false)
check("a message", carry({ "MessageDisplay" }), false)
check("waiting for a press", carry({ "InteractCheck", "ActivateCommonObject" }), false)
check("waiting for a press, saved", carry({ "InteractCheck", "PropsSaveStateMarkerAction" }), false)
-- the windmill's crank door (sm81_125_CrankDoor_00_Door_KeyOpen): Success goes on to its scene, with the game's own player in it
check("a scene with the player", carry({ "PropsSaveStateMarkerAction", "InteractEventSet" }), false)
check("a use that goes on to such a scene", carry({ "SetDrawAction", "ActivateCommonObject", "FsmStateSet" }, true), false)
check("the same in a tree without one", carry({ "SetDrawAction", "ActivateCommonObject", "FsmStateSet" }, false), true)
check("the prompt off (it goes on to the bag by itself)", carry({ "ActivateCommonObject" }), false)
check("a crest slot going on to End by itself", decide(false, "Success", "End", false, true), nil)
check("the cut gate used here: the friend isn't put through it", decide(true, "InteractCheck", "Success", false, true), "hold")
check("the cut gate, its event over", decide(true, "Success", "End", false, true), "end")
check("the cut gate, Success never seen", decide(true, "InteractCheck", "End", false, true), "end")
check("the cut gate, ended here on the friend's word", decide(true, "InteractCheck", "End", true, true), nil)
check("the cut gate seen first at End (a load)", decide(true, nil, "End", false, true), nil)
check("the cut gate from Init (a load)", decide(true, "Init", "End", false, true), nil)
check("the cut gate, still at End", decide(true, "End", "End", false, true), nil)
check("the cut gate, not settled", decide(true, "Success", "End", false, false), nil)
check("the cut gate, a failed try", decide(true, "InteractCheck", "Failed", false, true), nil)
-- slot_id(anchored, parent_name, x, y, z, slot_name): the slot's parent under a set model, or the parent itself one
check("a crest slot keeps its id", slot_id("sm80_075_TempleGate_00_3KeyLock@1.0,2.0,3.0/CheckTemplateGate_ItemPosB", "CheckTemplateGate_ItemPosB", 9, 9, 9, "ItemUseCheck"),
    "sm80_075_TempleGate_00_3KeyLock@1.0,2.0,3.0/CheckTemplateGate_ItemPosB")
check("a slot straight under its set model", slot_id(nil, "sm81_154_FenceGate_00_DoubleDoor_CutOpen", -15.5, -45.7, 161.3, "Fsm_KeyUse"),
    "sm81_154_FenceGate_00_DoubleDoor_CutOpen@-15.5,-45.7,161.3/Fsm_KeyUse")
-- a slot under no set model (Beneviento's projector, a house's lock): by its own name and place
local free = coop8_gimmicks_slot_free_id
if not free then return "FAIL coop8_gimmicks_slot_free_id missing" end
check("a slot standing free", free("st04_ProjectorPuzzle", -287.1, -23.0, 1.3), "st04_ProjectorPuzzle@-287.1,-23.0,1.3/-")
check("one that is a set model itself", free("sm80_149_Duct_00_Open", -292.5, -23, 4.1), "sm80_149_Duct_00_Open@-292.5,-23.0,4.1/-")
check("a mask on Rose's altar (coop8_rose.lua's)", free("sm90_116_MaskA_00", 1, 2, 3), nil)
check("a scene actor's own", free("sm80_149_c21e131", 1, 2, 3), nil)
check("a name with a space", free("Fsm ItemUse", 1, 2, 3), "Fsm_ItemUse@1.0,2.0,3.0/-")
check("no set model anywhere", slot_id(nil, "Dynamic_Root", 0, 0, 0, "Fsm_KeyUse"), nil)
check("a scene actor's", slot_id(nil, "sm81_154_c21e131", 0, 0, 0, "Fsm_KeyUse"), nil)
return (bad == 0 and "PASS all" or ("FAIL " .. bad)) .. "\n" .. table.concat(out, "\n")
