-- t_tool_clip_rules.lua (dev test, pure): the tool of a prop's event - the bolt cutters at the village's cutter gate
-- (owner 2026-12-21: "my friend didn't see the bolt cutters when I opened the gate"). The cutters
-- (sm90_056_ChainCutter_00_Set) are a hidden child of the chain (sm80_423_CutChain_00_CutChain) with no clips of their
-- own: in the game that cuts, the event plays clip 0 of the chain's own list (sm90_056_Event_Cut_Chain) on them, frame
-- for frame with the chain's clip (sm80_423_Event_Cut_Chain). The friend's game finds that clip by its name.
local clip = coop8_gimmicks_tool_clip
if not clip then return "FAIL coop8_gimmicks_tool_clip missing" end
local out, bad = {}, 0
local function check(what, got, want)
    if got ~= want then bad = bad + 1 end
    out[#out + 1] = string.format("%s %s: %s (want %s)", got == want and "PASS" or "FAIL", what, tostring(got), tostring(want))
end
local CHAIN, CUT = "sm80_423_CutChain_00_CutChain", "sm90_056_ChainCutter_00_Set"
check("the cutters at the chain's cut", clip(CHAIN, "sm80_423_Event_Cut_Chain", CUT), "sm90_056_Event_Cut_Chain")
check("the chain's waiting state has its own name: the list has no such clip, the caller finds none",
    clip(CHAIN, "sm80_423_Event_Cut_Chain_PS", CUT), "sm90_056_Event_Cut_Chain_PS")
check("a state that isn't named after the prop", clip(CHAIN, "Open", CUT), nil)
check("a state of another prop's", clip(CHAIN, "sm80_075_Gimmick_Open", CUT), nil)
check("the prop's id alone", clip(CHAIN, "sm80_423_", CUT), nil)
check("a child that is no set model", clip(CHAIN, "sm80_423_Event_Cut_Chain", "InteractEvent"), nil)
check("a child that is another piece of the prop itself", clip(CHAIN, "sm80_423_Event_Cut_Chain", "sm80_423_CutChain_01"), nil)
check("no state", clip(CHAIN, nil, CUT), nil)
check("no prop name", clip(nil, "sm80_423_Event_Cut_Chain", CUT), nil)
check("no child name", clip(CHAIN, "sm80_423_Event_Cut_Chain", nil), nil)
return (bad == 0 and "PASS all " or ("FAIL " .. bad .. " ")) .. table.concat(out, " | ")
