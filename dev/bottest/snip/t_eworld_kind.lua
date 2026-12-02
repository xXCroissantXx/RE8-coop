-- t_eworld_kind.lua (dev test, instant): which restart of our world the friend is told of, and what we keep for it.
--   * A Restart (game over / pause menu) is followed 0.04 s later by the game's own requestLoadGameJump (bot B,
--     2026-12-02): it stays a Restart ("eworld retry"), not a load (which made the friend forget every kill of ours,
--     those before the checkpoint too). A load on its own is a load, a New Game a New Game.
--   * coop8_enemies_our_restart(kind, now): a Restart puts every enemy we told the friend was killed or finished
--     (E.mine) up to be looked at again (E.recheck, see coop8_enemies_recheck); a load or a New Game, after which the
--     friend forgets them all, forgets them here too.
local E = coop8_enemies
if not (E and coop8_enemies_on_jump and coop8_enemies_our_restart) then return "FAIL coop8_enemies_on_jump / _our_restart missing" end
local saved_jump, saved_mine, saved_recheck = E.jump, E.mine, E.recheck
local out, bad = {}, 0
local function check(what, got, want)
    if got ~= want then bad = bad + 1 end
    out[#out + 1] = string.format("%s %s: %s (want %s)", got == want and "PASS" or "FAIL", what, tostring(got), tostring(want))
end
local ok, err = pcall(function()
    -- (E.jump is set and cleared in this one call: nothing is sent, the frame loop never sees it)
    E.jump = nil coop8_enemies_on_jump("retry") coop8_enemies_on_jump("load")
    check("a Restart and its own load", E.jump and E.jump.kind, "retry")
    E.jump = nil coop8_enemies_on_jump("load")
    check("a load", E.jump and E.jump.kind, "load")
    E.jump = nil coop8_enemies_on_jump("new")
    check("a New Game", E.jump and E.jump.kind, "new")
    E.jump = nil
    E.mine, E.recheck = { a = true, b = true }, {}
    coop8_enemies_our_restart("retry", 100)
    check("Restart: both looked at again", (E.recheck.a and E.recheck.a.t) == 100 and (E.recheck.b and E.recheck.b.t) == 100, true)
    check("Restart: still ours", E.mine.a == true and E.mine.b == true, true)
    coop8_enemies_our_restart("load", 200)
    check("load: forgotten", next(E.mine) == nil and next(E.recheck) == nil, true)
end)
E.jump, E.mine, E.recheck = saved_jump, saved_mine, saved_recheck
if not ok then return "FAIL error: " .. tostring(err) end
return (bad == 0 and "PASS all" or ("FAIL " .. bad)) .. "\n" .. table.concat(out, "\n")
