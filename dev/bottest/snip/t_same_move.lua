-- t_same_move.lua (dev test, pure): two players in one scripted move. A passage is made for one player: the friend,
-- in first person, crawled through the cellar's closet passage (sm80_397_Closet_00_GoThrough) 4.4 s behind the owner
-- and saw him crouched in the air above him - ahead in the same crawl, then crouched at its way out - and crawling
-- under the cabinet together the owner saw the two bodies overlap (playtest 2026-12-05). So while our player's move
-- runs, the friend's body is hidden if the friend has been in that same move (the same controller, "name@x,y,z" as
-- "wjack" sends it) within the last 60 s: ahead of us in it, or just out of it.
--   coop8_ghost_same_move(ours, theirs, theirs_t, now)   ours: our move's controller (nil: none); theirs, theirs_t:
--       the friend's last move's controller and when the friend was last seen in it (nil: never)
local same = coop8_ghost_same_move
if not same then return "FAIL coop8_ghost_same_move missing" end
local out, bad = {}, 0
local function check(what, got, want)
    if got ~= want then bad = bad + 1 end
    out[#out + 1] = string.format("%s %s: %s (want %s)", got == want and "PASS" or "FAIL", what, tostring(got), tostring(want))
end
local K = "PlayerControl@120.4,-35.7,197.4"
check("both in the crawl now", same(K, K, 100, 100), true)
check("the friend out of it 4.4 s ago, we still in it", same(K, K, 100, 104.4), true)
check("the friend in it 59 s ago", same(K, K, 100, 159), true)
check("the friend in it 61 s ago", same(K, K, 100, 161), false)
check("we in no move", same(nil, K, 100, 100), false)
check("the friend in another move (the closet beside it)", same(K, "PlayerControl@120.4,-38.8,196.1", 100, 100), false)
check("the friend in no move yet", same(K, nil, nil, 100), false)
-- The friend's move reaches the rule by its placed key: the "wjack" receiver (coop8_weapons) hands it to
-- coop8_ghost_jack beside the body's own clip key, which leaves the place out (a grab's controller moves). Live
-- 2026-12-05 it handed on only "PlayerControl#0", never equal to our "PlayerControl@3.1,-26.8,14.5", and the body
-- stayed drawn (t_same_move_live.py). coop8_ghost_jack is stubbed for the call, so no clip is asked for.
local real, got = coop8_ghost_jack, nil
coop8_ghost_jack = function(...) got = { ... } return true end
local ok, err = pcall(function()
    for _, h in ipairs(coop8_event_handlers or {}) do
        h("wjack " .. K .. " 0 1 Environment/Props/Animation/sm80_397/motlist/sm80_397.motlist")
    end
end)
coop8_ghost_jack = real
check("the receiver hands on the friend's move by its placed key", ok and got and got[4] or tostring(err), K)
return (bad == 0 and "PASS all" or ("FAIL " .. bad)) .. "\n" .. table.concat(out, "\n")
