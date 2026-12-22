-- t_resync_props.lua (bot test, 2026-12-22): a friend's re-sync of every prop here, all in one frame. Nothing is read or set
-- while the lines come in (each one read every prop of the area before: a hitch), they are looked at in turn, and lines
-- that change nothing are gone within a few looks, leaving the props as they are.
local before = coop8_gimmick_states()
local ids = {}
for id, st in pairs(before) do if st ~= "" and id:sub(-2) ~= "#P" then ids[#ids + 1] = id end end
table.sort(ids)
if #ids < 5 then return "SKIP only " .. #ids .. " props here" end
-- a newer change of the friend's overtakes a line that waits
local newer = "not looked at"
do
    local G, id = coop8_gimmicks, ids[1]
    local st = tostring(before[id]):gsub("%s", "_")
    for _, h in ipairs(coop8_event_handlers) do h("fsmsync " .. id .. " " .. st, 1) end
    for _, h in ipairs(coop8_event_handlers) do h("fsm " .. id .. " " .. st, 1) end
    newer = G.pending_sync[id] == nil and "gone" or "still waiting"        -- (just after a load the newer one waits in its place)
end
local N = 60
local t0 = os.clock()
for i = 1, N do
    local id = ids[(i - 1) % #ids + 1]
    local text = "fsmsync " .. id .. " " .. tostring(before[id]):gsub("%s", "_")
    for _, h in ipairs(coop8_event_handlers) do h(text, 1) end
end
local ms = (os.clock() - t0) * 1000
local ME = { t = os.clock() }
TRP = ME
re.on_frame(function()
    if TRP ~= ME or ME.result then return end
    if os.clock() - ME.t < 4 then return end
    local G, left = coop8_gimmicks, 0
    for i = 1, math.min(N, #ids) do if G.pending[ids[i]] ~= nil and before[ids[i]] ~= nil then left = left + 1 end end
    local now, changed = coop8_gimmick_states(), {}
    for id, st in pairs(before) do if now[id] and now[id] ~= st then changed[#changed + 1] = id .. " " .. st .. "->" .. now[id] end end
    local ok = newer == "gone" and ms < 6 and left == 0 and #changed == 0
    ME.result = (ok and "PASS" or "FAIL") .. string.format(" %d lines of %d props taken in %.0f ms (want under 6), %d still waiting 4 s later, %d props changed %s; overtaken: %s",
        N, #ids, ms, left, #changed, changed[1] or "", newer)
end)
return "running 5 s"
