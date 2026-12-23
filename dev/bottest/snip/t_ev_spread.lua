-- t_ev_spread.lua (bot test, 2026-12-23): a burst of the friend's events is handled over several frames, in order, each once. All in
-- one frame, the world check's repairs (8-11 ms each) made one of 27 ms.
if type(coop8_ev_some) ~= "function" then return "FAIL t_ev_spread: no coop8_ev_some" end
local bad, t, done, ack = {}, 0, {}, 10
local evs = {}
for i = 1, 40 do evs[i] = { n = i, text = tostring(i), cost = (i % 10 == 0) and 0.009 or 0.0002 } end
local function clock() return t end
local function handle(e) t = t + e.cost done[#done + 1] = e.n end
local frames, worst, rest = 0, 0, true
while rest and frames < 100 do
    local t0 = t
    ack, rest = coop8_ev_some(evs, ack, handle, clock)
    frames = frames + 1
    worst = math.max(worst, t - t0)
end
local want = {}
for i = 11, 40 do want[#want + 1] = i end
if table.concat(done, ",") ~= table.concat(want, ",") then bad[#bad + 1] = "handled " .. table.concat(done, ",") end
if ack ~= 40 then bad[#bad + 1] = "ack " .. tostring(ack) end
if frames < 3 or frames > 10 then bad[#bad + 1] = frames .. " frames" end
if worst > 0.0131 then bad[#bad + 1] = string.format("%.1f ms in one frame", worst * 1000) end
local a2, r2 = coop8_ev_some(evs, 40, handle, clock)
if a2 ~= 40 or r2 or #done ~= 30 then bad[#bad + 1] = "handled again" end
-- one that fails is still counted: never handled over and over
local a3 = coop8_ev_some({ { n = 41, text = "x" } }, 40, function() error("no") end, clock)
if a3 ~= 41 then bad[#bad + 1] = "a failing one: ack " .. tostring(a3) end
if #bad > 0 then return "FAIL t_ev_spread: " .. table.concat(bad, "; ") end
return string.format("PASS t_ev_spread: 30 events in order over %d frames, %.1f ms at most", frames, worst * 1000)
