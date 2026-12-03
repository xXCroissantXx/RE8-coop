-- t_frame_clock_step.lua (dev test, instant): the game's frame clock (coop8_frame_clock: everything the friend's body,
-- its pose, its arms and the enemy copies move by) never steps backward, and stays within 30 ms of os.clock.
-- After a hitch the game makes the lost time up (bot A 2026-12-02: a 0.1-0.4 s frame, then ElapsedSecond at its
-- 33.3 ms cap until the game's time has caught up with the wall's; 1 s and over it drops). The clock was put at the
-- wall at the hitch, ran ahead while the game made it up, and was put back on the wall once more than 30 ms ahead: 10
-- backward steps of 5-16 ms in 6 hitches. Fed here: two of those hitches as measured, frame by frame (the wall's step,
-- ElapsedSecond; ms), to coop8_frame_clock_step.
if not coop8_frame_clock_step then return "FAIL coop8_frame_clock_step missing" end
local RUNS = {
    { { 14.7, 15.0 }, { 14.1, 13.7 }, { 107.1, 33.3 }, { 21.9, 33.3 }, { 17.0, 33.3 }, { 11.0, 33.3 }, { 14.0, 33.3 },
      { 11.1, 16.1 }, { 11.8, 11.2 }, { 11.2, 11.5 } },
    { { 10.6, 10.3 }, { 16.3, 16.9 }, { 119.9, 33.3 }, { 24.0, 33.3 }, { 12.1, 33.3 }, { 12.9, 33.3 }, { 14.8, 33.3 },
      { 10.4, 27.0 }, { 13.9, 14.0 }, { 13.0, 12.4 } },
}
local bad = {}
local frames, most_back, most_off = 0, 0, 0
for ri, run in ipairs(RUNS) do
    local wall = 1000.0
    local t = wall
    for fi, f in ipairs(run) do
        wall = wall + f[1] / 1000
        local nt = coop8_frame_clock_step(t, f[2] / 1000, wall)
        frames = frames + 1
        local back, off = t - nt, math.abs(nt - wall)
        most_back, most_off = math.max(most_back, back), math.max(most_off, off)
        if back > 0 then bad[#bad + 1] = string.format("run %d frame %d: back %.1f ms", ri, fi, back * 1000) end
        if off > 0.03 + 1e-9 then bad[#bad + 1] = string.format("run %d frame %d: %.1f ms from the wall", ri, fi, off * 1000) end
        t = nt
    end
end
return (#bad == 0 and "PASS" or "FAIL") .. string.format(" %d frames after two measured hitches: furthest back %.1f ms (want none),"
    .. " furthest from the wall %.1f ms (want <= 30)", frames, most_back * 1000, most_off * 1000)
    .. (#bad > 0 and ("; " .. table.concat(bad, ", ")) or "")
