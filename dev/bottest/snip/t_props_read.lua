-- t_props_read.lua (bot test, 2026-12-22): one look at all the props was 6-12 ms, a slow frame twice a second. Quicker now,
-- and what it finds is what a look that names everything afresh finds.
local G = coop8_gimmicks
local function cnt(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end
coop8_gimmick_states() coop8_gimmick_states()
local best, worst = 1e9, 0
for _ = 1, 24 do
    local t0 = os.clock()
    coop8_gimmick_states()
    local d = (os.clock() - t0) * 1000
    best, worst = math.min(best, d), math.max(worst, d)
end
local quick = coop8_gimmick_states()
if not coop8_gimmicks_read_afresh then return string.format("FAIL no afresh; %d props, best %.1f ms worst %.1f ms", cnt(quick), best, worst) end
coop8_gimmicks_read_afresh()
local full = coop8_gimmick_states()
local diff = {}
-- (a prop the game moves, the obelisk 112.2 -> 112.1, is named by its new place: the same one)
local function moved(t, id, s)
    local n, x, y, z = id:match("^(.-)@([-%d%.]+),([-%d%.]+),([-%d%.]+)")
    for k, v in pairs(t) do
        local m, a, b, c = k:match("^(.-)@([-%d%.]+),([-%d%.]+),([-%d%.]+)")
        if m == n and v == s and math.abs(a - x) + math.abs(b - y) + math.abs(c - z) < 0.5 then return true end
    end
end
for id, s in pairs(full) do if quick[id] ~= s and not moved(quick, id, s) then diff[#diff + 1] = id .. ": " .. tostring(quick[id]) .. " / " .. s end end
for id, s in pairs(quick) do if full[id] == nil and not moved(full, id, s) then diff[#diff + 1] = id .. ": gone" end end
return string.format("%s %d props, best %.1f ms, worst %.1f ms; %d differ %s", (#diff == 0 and best < 5 and cnt(full) > 0) and "PASS" or "FAIL",
    cnt(full), best, worst, #diff, table.concat(diff, "; "):sub(1, 300))
