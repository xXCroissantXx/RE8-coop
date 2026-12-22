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
check("no set model anywhere", slot_id(nil, "Dynamic_Root", 0, 0, 0, "Fsm_KeyUse"), nil)
check("a scene actor's", slot_id(nil, "sm81_154_c21e131", 0, 0, 0, "Fsm_KeyUse"), nil)
return (bad == 0 and "PASS all" or ("FAIL " .. bad)) .. "\n" .. table.concat(out, "\n")
