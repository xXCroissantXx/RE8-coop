-- t_hello_retry.lua (dev test, review M11 2026-11-29): our link "restarts" twice, 3 s apart; the second restart's
-- hello, held back by the 10 s limit between hellos, still goes out once the limit has passed (before, it was lost).
-- A restart is stood in for by coopnet_status.txt reading "evRecv=0" (fs.read, for this test only) while our ack is
-- above 10; the ack is put back right after each one. Hellos are counted through coop8_send_event (wrapped, put back
-- after). Needs a connected session that has handled more than 11 events. Answers "running", then THR.result (~30 s).
local ack0 = coop8_ev_ack
if not ack0 or ack0 < 12 then return "SKIP our ack is " .. tostring(ack0) .. " (needs more than 11 handled events)" end
if THR_SEND and coop8_send_event == THR_SEND then coop8_send_event = THR.real_send end      -- an earlier run's wrapper
if THR_READ and fs.read == THR_READ then fs.read = THR.real_read end
local ME = { t0 = os.clock(), n = 0, fake = false, step = 0, real_send = coop8_send_event, real_read = fs.read, ack0 = ack0 }
THR = ME
THR_SEND = function(text, ...)
    if type(text) == "string" and text:match("^hello") then ME.n = ME.n + 1 ME.last_hello = os.clock() end
    return ME.real_send(text, ...)
end
THR_READ = function(name, ...)
    if ME.fake and name == "coopnet_status.txt" then return "evRecv=0\n" end
    return ME.real_read(name, ...)
end
coop8_send_event, fs.read = THR_SEND, THR_READ
local function put_back()
    if coop8_send_event == THR_SEND then coop8_send_event = ME.real_send end
    if fs.read == THR_READ then fs.read = ME.real_read end
end
re.on_frame(function()
    if THR ~= ME or ME.result then return end
    local t = os.clock() - ME.t0
    if ME.fake and coop8_ev_ack == 0 then          -- the restart was seen: the ack back as it was
        ME.fake = false
        coop8_ev_ack = ME.ack0
        ME.seen = (ME.seen or 0) + 1
    end
    local quiet = os.clock() - (ME.last_hello or (ME.t0 - 100))
    if ME.step == 0 and t > 2 and quiet > 11 then  -- no hello in the last 11 s: none is held back from before
        ME.base, ME.t1 = ME.n, os.clock()
        ME.fake, ME.step = true, 1
    elseif ME.step == 1 and os.clock() - ME.t1 > 3.5 then
        ME.after1 = ME.n - ME.base
        ME.fake, ME.step = true, 2
    elseif ME.step == 0 and t > 40 then
        put_back()
        ME.result = "SKIP hellos kept going out for 40 s (no quiet 11 s to start from)"
    elseif ME.step == 2 and os.clock() - ME.t1 > 17 then
        ME.fake = false
        coop8_ev_ack = math.max(coop8_ev_ack or 0, ME.ack0)
        put_back()
        local total = ME.n - ME.base
        local bad = {}
        if (ME.seen or 0) ~= 2 then bad[#bad + 1] = "restarts seen " .. tostring(ME.seen or 0) .. " (want 2)" end
        if ME.after1 ~= 1 then bad[#bad + 1] = "hellos after the first restart " .. tostring(ME.after1) .. " (want 1)" end
        if total ~= 2 then bad[#bad + 1] = "hellos in all " .. total .. " (want 2: the second one owed until 10 s passed)" end
        ME.result = (#bad == 0 and "PASS" or ("FAIL " .. table.concat(bad, "; "))) ..
            string.format(" (hellos %d, restarts seen %s, ack %d)", total, tostring(ME.seen), coop8_ev_ack or -1)
    end
end)
return "running: read THR.result after 30 s (at most 45 s)"
