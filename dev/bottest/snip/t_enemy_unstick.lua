-- t_enemy_unstick.lua (dev test, pure): when our copy of an enemy the friend's game runs is warped there
-- (app.MoveController.warp) instead of moved by its transform. Bot B 2026-12-01, the barn fight: two lycans that jumped
-- off a roof in A's game stayed on the roof in B's, 10 m from their lines for minutes (a transform move doesn't take
-- the character controller past the roof's edge); one warp put them on their lines, and the transform moves kept them
-- there. coop8_enemies_unstick(d, off_since, last_warp, now, snap, gliding) -> warp?, off_since
local U = coop8_enemies_unstick
if not U then return "FAIL coop8_enemies_unstick missing" end
local out, bad = {}, 0
local function check(what, w, s, want_w, want_s)
    local ok = w == want_w and s == want_s
    if not ok then bad = bad + 1 end
    out[#out + 1] = (ok and "ok   " or "BAD  ") .. what .. ": warp=" .. tostring(w) .. " since=" .. tostring(s)
        .. (ok and "" or (" (want " .. tostring(want_w) .. " " .. tostring(want_s) .. ")"))
end
local w, s
w, s = U(0.5, nil, nil, 10.0, 4.0, false) check("on its line", w, s, false, nil)
w, s = U(2.0, nil, nil, 10.0, 4.0, false) check("2 m off: the count starts", w, s, false, 10.0)
w, s = U(2.0, 10.0, nil, 10.2, 4.0, false) check("2 m off for 0.2 s: not yet", w, s, false, 10.0)
w, s = U(2.0, 10.0, nil, 10.4, 4.0, false) check("2 m off for 0.4 s: stuck, warp", w, s, true, nil)
w, s = U(1.0, 10.0, nil, 10.5, 4.0, false) check("back within 1.5 m: the count ends", w, s, false, nil)
w, s = U(9.0, nil, nil, 10.0, 4.0, false) check("9 m off: warp at once", w, s, true, nil)
w, s = U(9.0, nil, 9.8, 10.0, 4.0, false) check("warped 0.2 s ago: not again yet", w, s, false, nil)
w, s = U(2.0, 9.9, 9.8, 10.0, 4.0, false) check("warped 0.2 s ago, counting: the count is kept", w, s, false, 9.9)
w, s = U(9.0, nil, 9.4, 10.0, 4.0, false) check("warped 0.6 s ago and still 9 m off: again", w, s, true, nil)
w, s = U(9.0, nil, nil, 10.0, 12.0, true) check("gliding after a handover, 9 m off: it glides", w, s, false, nil)
w, s = U(13.0, nil, nil, 10.0, 12.0, true) check("gliding, 13 m off: warp", w, s, true, nil)
return (bad == 0 and "PASS all" or ("FAIL " .. bad)) .. "\n" .. table.concat(out, "\n")
