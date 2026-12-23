-- t_look_turns.lua (dev test, one frame): the props' looks take turns, one a frame (2026-12-23: four came due in one frame, a
-- hitch of up to 15 ms twice a second), in their order, none waiting for one that isn't due; and the world check's records by
-- group: the same ones as asking every record for its group.
local bad = {}
if not coop8_gimmicks_turn then return "FAIL t_look_turns: no coop8_gimmicks_turn" end
if not coop8_check_buckets then return "FAIL t_look_turns: no coop8_check_buckets" end
local ran, due = {}, { a = true, b = true, c = false, d = true, e = true }
local function look(k) return { k, function() if not due[k] then return false end due[k] = false ran[#ran + 1] = k if k == "b" then error("b fails") end end } end
local looks = { look("a"), look("b"), look("c"), look("d"), look("e") }
local at, errs = 0, 0
for i = 1, 4 do
    local n = #ran
    at = coop8_gimmicks_turn(looks, at, 1, function() errs = errs + 1 end)
    if #ran ~= n + 1 then bad[#bad + 1] = "frame " .. i .. " ran " .. (#ran - n) end
end
if table.concat(ran) ~= "abde" then bad[#bad + 1] = "order " .. table.concat(ran) end
if errs ~= 1 then bad[#bad + 1] = "errors told " .. errs end
local at2 = coop8_gimmicks_turn(looks, at, 1, function() end)
if #ran ~= 4 then bad[#bad + 1] = "ran one that wasn't due" end
due.c = true
coop8_gimmicks_turn(looks, at2, 1, function() end)
if ran[5] ~= "c" then bad[#bad + 1] = "c, due now, got no turn" end
-- the groups
local census = {}
for i = 1, 500 do census[coop8_check_key and string.format("%08x%024x", (i * 2654435761) & 0xffffffff, i)] = { hash = i } end
local by = coop8_check_buckets(census)
local n = 0
for b, keys in pairs(by) do for _, k in ipairs(keys) do n = n + 1 if not census[k] or coop8_check_bucket_of(k) ~= b then bad[#bad + 1] = "wrong group" break end end end
if n ~= 500 then bad[#bad + 1] = "records in groups " .. n end
if coop8_check_buckets(census) ~= by then bad[#bad + 1] = "grouped again for the same census" end
census = { [string.rep("a", 32)] = { hash = 1 } }
if coop8_check_buckets(census) == by then bad[#bad + 1] = "an old census's groups" end
-- each address is named again once in 60 looks, and never many at one look
if coop8_gimmicks_renew then
    local most = 0
    for look = 1, 60 do local k = 0 for i = 1, 1200 do if coop8_gimmicks_renew(0x1f0000000 + i * 0x90, look) then k = k + 1 end end most = math.max(most, k) end
    local times = 0
    for look = 7, 66 do if coop8_gimmicks_renew(0x1f0000990, look) then times = times + 1 end end
    if times ~= 1 then bad[#bad + 1] = "named again " .. times .. " times in 60 looks" end
    if most > 90 then bad[#bad + 1] = most .. " of 1200 at one look" end
else bad[#bad + 1] = "no coop8_gimmicks_renew" end
if #bad > 0 then return "FAIL t_look_turns: " .. table.concat(bad, "; ") end
return "PASS t_look_turns: one look a frame, in order; the check's groups right"
