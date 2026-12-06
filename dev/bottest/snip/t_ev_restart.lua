-- t_ev_restart.lua (dev test, instant): our event ack starts again when our CoopNet started over, and only then.
-- 2026-12-05 (t_ev_compat.py): in a burst of 100 events both bots took their own CoopNet for restarted ("evRecv 4 <
-- our ack 104": coopnet_status.txt is written once a second, the events came faster), handled again every event still
-- in coopnet_rx.txt and said hello, so the friend sent its whole state again. Now CoopNet puts its start's stamp on
-- coopnet_rx.txt's first line ("@R <run>"): a new stamp is a restart. An older CoopNet writes none: then a file whose
-- events all lie below our ack is one (its count started over at 1). A first stamp is taken only with events to judge
-- it by: one taken from a file with none, right after an older CoopNet restarted, made a bot miss every event till the
-- new count passed its old ack (ack 550, events 1-14).
-- coop8_ev_restarted(stamp we go by, this file's stamp, our ack, the newest event in this file)
--   -> restarted?, the stamp to go by from now on
local bad = {}
local function check(want, want_keep, why, ...)
    local ok, got, keep = pcall(coop8_ev_restarted, ...)
    if not ok then bad[#bad + 1] = why .. ": " .. tostring(got) return end
    if got ~= want then bad[#bad + 1] = why .. ": restarted " .. tostring(got) end
    if keep ~= want_keep then bad[#bad + 1] = why .. ": goes by " .. tostring(keep) end
end
check(false, "7", "a burst, same CoopNet", "7", "7", 104, 104)
check(false, "7", "same CoopNet, no events", "7", "7", 104, nil)
check(true, "9", "a new CoopNet after events", "7", "9", 439, 3)
check(true, "9", "a new CoopNet, no events yet", "7", "9", 439, nil)
check(false, "9", "a new CoopNet before we handled any", "7", "9", 0, nil)
check(false, "7", "the first CoopNet we see", nil, "7", 50, 50)
check(false, "7", "the first CoopNet we see, nothing handled yet", nil, "7", 0, nil)
check(true, "7", "the first stamp we see, its events all below our ack (an older CoopNet before it)", nil, "7", 147, 5)
check(false, nil, "the first stamp we see, no events to judge it by", nil, "7", 550, nil)
check(true, nil, "older CoopNet: its events all below our ack", nil, nil, 147, 5)
check(false, nil, "older CoopNet: a burst", nil, nil, 4, 104)
check(false, nil, "older CoopNet: no events", nil, nil, 147, nil)
check(false, nil, "older CoopNet: the newest is our ack", nil, nil, 147, 147)
-- the live file and what we made of it
local rx = fs.read("coopnet_rx.txt") or ""
local run = rx:match("^@R (%d+)")
if not run then
    bad[#bad + 1] = "coopnet_rx.txt doesn't start with its CoopNet's stamp (" .. (rx:sub(1, 12):gsub("%c", "|")) .. ")"
elseif coop8_ev_run ~= run then
    bad[#bad + 1] = "we go by CoopNet " .. tostring(coop8_ev_run) .. ", the file is from " .. run
end
return #bad == 0 and "PASS" or ("FAIL " .. table.concat(bad, "; "))
