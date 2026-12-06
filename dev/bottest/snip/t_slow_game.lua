-- t_slow_game.lua (dev test, pure): a game slower than real time is logged. Owner 2026-12-05: "the first person player
-- is still faster than the third person"; on the bots both modes keep the same pace (x_pace3: sprint 4.18 / 4.15 m/s,
-- walk 2.64 / 2.65, diagonals and a 90 deg camera turn alike) and the same scripted moves took the same real time in
-- both players' games. The engine moves its world at most 33.3 ms a frame and drops a stall of 0.8 s or more, so under
-- 30 fps, or with long stalls, everything in that game - its player too - goes slower than real time while the
-- friend's body keeps the friend's real pace. The game's own steps and the wall's are added up frame by frame (a freeze
-- over 2 s - a load, the window left - not counted) and every 30 s of wall a window ending under 95% is reported.
--   coop8_slow_game_step(acc, el, wall_step)   acc: the caller's table; el: the game's step (via.Application
--       ElapsedSecond); wall_step: the wall's. Returns share (0-1), fps when a window ends slow, else nil.
local step = coop8_slow_game_step
if not step then return "FAIL coop8_slow_game_step missing" end
local out, bad = {}, 0
local function check(what, ok, got)
    if not ok then bad = bad + 1 end
    out[#out + 1] = string.format("%s %s: %s", ok and "PASS" or "FAIL", what, tostring(got))
end
-- frames of `wall` s each, the game moving `el` each, for `secs` s of wall; returns every report (share, fps)
local function run(acc, wall, el, secs, reports)
    reports = reports or {}
    local n = math.floor(secs / wall + 0.5)
    for _ = 1, n do
        local s, f = step(acc, el, wall)
        if s then reports[#reports + 1] = { s, f } end
    end
    return reports
end
local function fmt(r) local t = {} for _, x in ipairs(r) do t[#t + 1] = string.format("%.3f@%.0ffps", x[1], x[2]) end return "{" .. table.concat(t, " ") .. "}" end

local r = run({}, 1 / 60, 1 / 60, 61)
check("60 fps for 61 s: nothing", #r == 0, fmt(r))
r = run({}, 0.049, 1 / 30, 29)
check("20 fps for 29 s: nothing yet (the window is 30 s)", #r == 0, fmt(r))
r = run({}, 0.049, 1 / 30, 31)
check("20 fps for 31 s: one window at 68% of real time, 20 fps", #r == 1 and math.abs(r[1][1] - 0.680) < 0.01 and math.abs(r[1][2] - 20.4) < 0.5, fmt(r))
-- stalls the game drops: a 1 s frame moves the world 33 ms (the rest never made up)
local acc = {}
r = run(acc, 1 / 60, 1 / 60, 10)
step(acc, 1 / 30, 1.0)
r = run(acc, 1 / 60, 1 / 60, 20, r)
check("one dropped 1 s stall in 30 s: nothing (97%)", #r == 0, fmt(r))
acc, r = {}, {}
for _ = 1, 4 do
    run(acc, 1 / 60, 1 / 60, 6.5, r)
    step(acc, 1 / 30, 1.0)
end
r = run(acc, 1 / 60, 1 / 60, 4, r)
check("four dropped 1 s stalls in 30 s: one window at 87%", #r == 1 and math.abs(r[1][1] - 0.871) < 0.01, fmt(r))
acc = {}
r = run(acc, 1 / 60, 1 / 60, 10)
step(acc, 1 / 30, 5.0)                     -- a load: not counted
r = run(acc, 1 / 60, 1 / 60, 25, r)
check("a 5 s freeze (a load) in 35 s of 60 fps: nothing", #r == 0, fmt(r))
acc = {}
r = run(acc, 0.049, 1 / 30, 31)
r = run(acc, 1 / 60, 1 / 60, 31, r)
check("a slow window, then a normal one: one report", #r == 1, fmt(r))
return (bad == 0 and "PASS all" or ("FAIL " .. bad)) .. "\n" .. table.concat(out, "\n")
