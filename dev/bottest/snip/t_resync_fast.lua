-- t_resync_fast.lua (dev test, instant): answering the friend ("joinsync", as a hello does) sends our whole state
-- without the game standing still. Its ~180 lines went out one by one, each rewriting coopnet_ev_out.txt and logging
-- a line, about 4.5 ms a line: the game stopped for about a second whenever a friend joined or came back (2026-12-02).
-- PASS: the answer takes at most 30 ms more than making its lines, and every line is in the file CoopNet reads, in order.
local E = coop8_ev_out
if not (E and coop8_resync_providers and coop8_event_handlers and fs) then return "FAIL t_resync_fast: no event state" end
local want = {}
local p0 = os.clock()
for _, f in ipairs(coop8_resync_providers) do
    local ok, lines = pcall(f)
    if ok and lines then
        for _, l in ipairs(lines) do
            if not coop8_join_allows or coop8_join_allows(l) then want[#want + 1] = l end
        end
    end
end
local make = os.clock() - p0
local mark = E.seq
local t0 = os.clock()
for _, h in ipairs(coop8_event_handlers) do pcall(h, "joinsync") end   -- as from the friend
local took = os.clock() - t0
local got = {}
-- (2026-12-23: in the kept-open file once CoopNet reads that one)
local K = coop8_link
local _, inplace = nil, nil
if K and K.ev_says and K.e then _, inplace = coop8_link_unpack(fs.read(K.names.e) or "") end
for line in (inplace or fs.read("coopnet_ev_out.txt") or ""):gmatch("[^\n]+") do
    local id, text = line:match("^(%d+)\t(.*)$")
    id = tonumber(id)
    if id and id > mark then got[#got + 1] = { id = id, text = text } end
end
local fails = {}
if #want < 20 then fails[#fails + 1] = "only " .. #want .. " lines to send" end
if took > make + 0.03 then fails[#fails + 1] = string.format("took %.0f ms (making the lines: %.0f ms)", took * 1000, make * 1000) end
if #got < #want then fails[#fails + 1] = string.format("%d of %d lines in the file", #got, #want) end
for i, g in ipairs(got) do
    if g.id ~= mark + i then fails[#fails + 1] = "ids not in order at line " .. i break end
end
return (#fails == 0 and "PASS" or "FAIL") .. string.format(" t_resync_fast: %d lines, %.0f ms (making them %.0f ms)",
    #got, took * 1000, make * 1000) .. (#fails > 0 and ": " .. table.concat(fails, "; ") or "")
