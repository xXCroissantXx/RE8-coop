-- t_rx_gap.lua (dev test, pure): the friend's samples across a pause in their sending. Playtest 2026-12-05, the owner's
-- log: 26 times "friend restarted: sample history cleared" in one second, right after the friend loaded a save (their
-- game and scripts went on: no restart). Bots 2026-12-05 16:24 (B's coopnet_rx.txt read every 12 ms while A loaded):
-- A's samples went on seq 20152 -> 20153, its clock 9426.6 -> 9430.6 (nothing sent for 4.0 s), never a step back; B
-- logged 26 resets in 1.06 s. CoopNet keeps the friend's last 32 samples in the order they came, and every read looked
-- at all of them again: the ones from before the pause, over 5 s older than the newest, were taken for a restart on
-- each read until they left the 32 - and the friend's whole sample history was thrown away each time.
--   coop8_ghost_s1_take(st, rows, restart, take)   st = { seq, t }: the last sample taken (seq -1: none yet); rows: one
--       read's samples, oldest first (their numbers: seq, clock, ...); restart(): the friend's game or script started
--       again; take(f): a sample newer than the last one taken, in order.
local take_fn = coop8_ghost_s1_take
if not take_fn then return "FAIL coop8_ghost_s1_take missing" end
local out, bad = {}, 0
local function check(what, ok, got)
    if not ok then bad = bad + 1 end
    out[#out + 1] = string.format("%s %s: %s", ok and "PASS" or "FAIL", what, tostring(got))
end
local function sample(seq, t) return { seq, t, 1, 2, 3, 0, 0, 0, 1, 4, 1, 0, 0, 0 } end
-- samples coming in one by one, CoopNet's last 32 read after every `every` arrivals (and at the end)
local function run(stream, every)
    local st, ring, resets, taken = { seq = -1, t = -1e9 }, {}, 0, {}
    for i, s in ipairs(stream) do
        ring[#ring + 1] = s
        if #ring > 32 then table.remove(ring, 1) end
        if i % every == 0 or i == #stream then
            local rows = {}
            for k, r in ipairs(ring) do rows[k] = r end
            take_fn(st, rows, function() resets = resets + 1 end, function(f) taken[#taken + 1] = f[1] end)
        end
    end
    return resets, taken
end
-- a run of samples: n of them from seq s0 at clock t0, 1/30 s apart
local function stretch(list, s0, n, t0)
    for k = 0, n - 1 do list[#list + 1] = sample(s0 + k, t0 + k / 30) end
    return list
end
local function in_order(taken, from, to)
    if #taken ~= to - from + 1 then return false end
    for k, s in ipairs(taken) do if s ~= from + k - 1 then return false end end
    return true
end
local function rising(taken)
    for k = 2, #taken do if taken[k] <= taken[k - 1] then return false end end
    return true
end

-- 1. a load: nothing sent for 4.0 s (the bots' load) and for 6.0 s, then on as before. No restart, every sample once
-- (read less often than 32 come in, the ones that left the 32 unread are lost: the rest in order, none twice).
for _, gap in ipairs({ 4.0, 6.0 }) do
    for _, every in ipairs({ 1, 2, 40 }) do
        local s = stretch({}, 1, 300, 100)
        stretch(s, 301, 100, 100 + 299 / 30 + gap)
        local resets, taken = run(s, every)
        check(string.format("a %.0f s pause, read every %d: no restart", gap, every), resets == 0, resets)
        if every <= 32 then
            check(string.format("a %.0f s pause, read every %d: 1..400 taken once each", gap, every), in_order(taken, 1, 400), #taken)
        else
            check(string.format("a %.0f s pause, read every %d: in order, none twice", gap, every), rising(taken) and taken[#taken] == 400, #taken)
        end
    end
end
-- 2. the friend's game started again: counter and clock from the start. One restart, the new run taken.
do
    local s = stretch({}, 1, 300, 100)
    stretch(s, 1, 100, 20)
    local resets, taken = run(s, 2)
    check("the friend's game restarted: one restart", resets == 1, resets)
    local new = {}
    for k = 301, #taken do new[#new + 1] = taken[k] end
    check("the friend's game restarted: the new run's 1..100 taken", in_order(new, 1, 100), #new)
end
-- 3. the friend's scripts reloaded: counter from the start, clock goes on. One restart.
do
    local s = stretch({}, 1, 400, 100)
    stretch(s, 1, 100, 100 + 400 / 30)
    local resets = run(s, 2)
    check("the friend's scripts reloaded: one restart", resets == 1, resets)
end
-- 4. one sample comes late (151 after 152): not taken, no restart.
do
    local s = stretch({}, 1, 150, 100)
    s[#s + 1] = sample(152, 100 + 151 / 30)
    s[#s + 1] = sample(151, 100 + 150 / 30)
    stretch(s, 153, 50, 100 + 152 / 30)
    local resets, taken = run(s, 1)
    local has151 = false
    for _, x in ipairs(taken) do if x == 151 then has151 = true end end
    check("a late sample: no restart", resets == 0, resets)
    check("a late sample: not taken", not has151 and #taken == 201, #taken)
end
-- 5. the same 32 read again and again (no new sample): nothing taken again.
do
    local st, rows, n = { seq = -1, t = -1e9 }, stretch({}, 1, 32, 100), 0
    for _ = 1, 5 do take_fn(st, rows, function() n = n + 100 end, function() n = n + 1 end) end
    check("the same samples read 5 times: taken once", n == 32, n)
end
return (bad == 0 and "PASS all" or ("FAIL " .. bad)) .. "\n" .. table.concat(out, "\n")
