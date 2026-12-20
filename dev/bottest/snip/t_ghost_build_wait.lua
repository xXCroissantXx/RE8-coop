-- t_ghost_build_wait.lua (dev test, playtest 2026-12-19). When the owner started a New Game, the friend's game built
-- the owner's body while it was still loading that game (02:03:54, the opening scene not even started): its standing
-- clip never bound, the body stayed hidden, and only after 30 s ("stand clip never bound: removing the ghost") was it
-- built again - by then the owner had changed character, which looked like the fix. Built again in play, it bound at
-- once. So:
--   1. the friend's body is built only once our game is settled in play (coop8_settled);
--   2. a body whose clip hasn't bound is built again after BIND_GIVEUP s (5), not 30.
local ok_build, give_up = coop8_ghost_build_ok, coop8_ghost_bind_giveup
if not (ok_build and give_up) then return "FAIL coop8_ghost_build_ok / coop8_ghost_bind_giveup missing" end
local bad, n = {}, 0
local function want(what, got, w)
    n = n + 1
    if got ~= w then bad[#bad + 1] = what .. ": " .. tostring(got) .. " (want " .. tostring(w) .. ")" end
end
want("samples, settled", ok_build(3, true), true)
want("samples, still loading", ok_build(3, false), false)
want("no samples, settled", ok_build(0, true), false)
want("no samples, loading", ok_build(0, false), false)
want("bound 1 s after the build: wait", give_up(100.0, 101.0), false)
want("4.9 s: wait", give_up(100.0, 104.9), false)
want("5.5 s: build again", give_up(100.0, 105.5), true)
want("30 s: build again", give_up(100.0, 130.0), true)
want("clock went back: wait", give_up(100.0, 50.0), false)
if #bad > 0 then return "FAIL " .. table.concat(bad, "; ") end
return "PASS " .. n .. " cases"
