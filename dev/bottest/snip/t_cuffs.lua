-- t_cuffs.lua (dev test, pure; playtest 2026-12-19: "im stuck in cuffs now but my friend is freed after the chase
-- sequence"). The host's log, in the handcuff chase (c02_1_Main 1400, holding it06_001_Prop_Handcuffs): at 21:51:56 the
-- mod let go of the game's hold on the inventory (meant for the knife tutorial's stuck hold), and at 21:51:57 it moved
-- the story 1400 -> 1450 on the friend's word, cutting the chase's own end short; the cuffs never came off. While our
-- player holds a story prop (it06: the cuffs) the game is running its own sequence: neither is done.
--   coop8_weapons_held_prop(path)          true for a held prop's model path (Character/It/it06/...)
--   coop8_story_push_ok(holding_prop)      false while holding one
--   coop8_items_hold_letgo_ok(holding_prop)
local f, g, h = coop8_weapons_held_prop, coop8_story_push_ok, coop8_items_hold_letgo_ok
if not (f and g and h) then return "FAIL coop8_weapons_held_prop / coop8_story_push_ok / coop8_items_hold_letgo_ok missing" end
local bad, out = 0, {}
local function check(what, got, want)
    if got ~= want then bad = bad + 1 end
    out[#out + 1] = (got == want and "ok   " or "BAD  ") .. what .. ": " .. tostring(got)
end
check("the cuffs", f("Character/It/it06/001/it06_001_Prop_Handcuffs"), true)
check("a handgun", f("Character/It/it02/000/it02_000_Handgun_01"), false)
check("the knife", f("Character/It/it01/000/it01_000_Blade_Knife"), false)
check("nothing held", f(nil), false)
check("story push, cuffs on", g(true), false)
check("story push, free", g(false), true)
check("hold let go, cuffs on", h(true), false)
check("hold let go, free", h(false), true)
return (bad == 0 and "PASS all" or ("FAIL " .. bad)) .. "\n" .. table.concat(out, "\n")
