-- t_nopause_rule.lua (dev test, owner 2026-12-20: "making the game not pause if you're in co op and someone opens their
-- inventory or pause menu and make it so the cutscene can't pause too"). The game pauses the world in
-- app.PauseManager.updatePauseState / updatePauseForModule(typeBits): the request bits, one per app.PauseType (InGameFull
-- 0 ... InGamePartialNoMovie 7, System 8; the pause menu 1, the inventory 32; bots 2026-12-20). With a friend linked the
-- mod hands those two the bits without the in-game ones: the world, the enemies and a cutscene go on, while PauseProxy
-- and the screens still see their pause (so they open and close as usual; clearing PauseProxy's own bits left the pause
-- menu unable to close). The System pause (the window losing focus, the Steam overlay) stays; alone nothing changes.
local f = coop8_nopause_bits
if not f then return "FAIL coop8_nopause_bits missing" end
local bad, n = {}, 0
local function want(what, got, w)
    n = n + 1
    if got ~= w then bad[#bad + 1] = string.format("%s: %s (want %s)", what, tostring(got), tostring(w)) end
end
want("pause menu", f(1, true), 0)
want("inventory", f(32, true), 0)
want("partial no movie", f(128, true), 0)
want("system pause stays", f(256, true), 256)
want("system and the pause menu", f(257, true), 256)
want("alone: the game's own", f(1, false), 1)
want("nothing", f(0, true), 0)
want("unreadable: left alone", f(nil, true), nil)
return (#bad == 0 and "PASS " or "FAIL ") .. (n - #bad) .. "/" .. n .. (#bad > 0 and " | " .. table.concat(bad, " | ") or "")
