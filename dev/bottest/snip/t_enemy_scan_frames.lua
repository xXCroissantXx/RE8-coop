-- t_enemy_scan_frames.lua (dev test, a few frames): the enemies' scan from one frame is never taken for the next
-- frame's, whatever clock its caller passes. The ghost hands its end-of-frame jobs (the snapshot's provider and
-- handlers) the frame clock - this frame's START - and a scan stamped by os.clock late in the last frame read as
-- "this frame" (2 ms) when that frame had little left after it (review 2026-12-02): the enemies the next frame's
-- update had removed were touched again (the SAFETY RULE).
-- How: frame N, at its end (re.on_frame): a scan, stamped by os.clock T. Frame N+1, nothing else having scanned yet:
-- asked with a clock reading T + 1 ms (what the frame clock reads then) -> a new scan wanted. A frame where something
-- else had scanned first (the poll, the pre-draw scan with enemy copies out) proves nothing: tried again, 30 times.
local E = coop8_enemies
if not (E and E.validate) then return "FAIL t_enemy_scan_frames: no coop8_enemies.validate" end
local ME = { step = 1, tries = 0 }
TESF = ME
local function again()
    ME.step, ME.tries = 1, ME.tries + 1
    if ME.tries >= 30 then ME.result = "SKIP t_enemy_scan_frames: something else scans every frame (enemy copies out?)" end
end
re.on_frame(function()
    if TESF ~= ME or ME.result then return end
    if ME.step == 1 then
        local n0, t = E.scans or 0, os.clock()
        E.validate(t)                                  -- frame N's scan, late in it, stamped t
        if (E.scans or 0) == n0 then again() return end    -- this frame's earlier scan taken: not stamped t
        ME.t, ME.n, ME.step = t, E.scans, 2
        return
    end
    local before = E.scans or 0
    if before ~= ME.n then again() return end          -- scanned already this frame: inconclusive
    E.validate(ME.t + 0.001)
    local after = E.scans or 0
    ME.result = (after > before and "PASS" or "FAIL") .. string.format(
        " t_enemy_scan_frames: the next frame, asked 1 ms after the last frame's scan: %s (scans %d -> %d)",
        after > before and "scanned again" or "the last frame's scan taken", before, after)
end)
return "running: read TESF.result"
