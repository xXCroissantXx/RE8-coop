-- t_revive_lost_up.lua (dev test, ~3 s, any game, no friend needed): a friend's "down" never followed by "up" or
-- "gameover" must not hold them down for good. Found in the 2026-12-01 suite: bot A went down, loaded a save, and
-- its revive script dropped its down state when its player was gone without telling bot B. Ten minutes later B
-- still had friend_down true: A's body sat on the ground (t_long_action failed on clip 305), and B's own fatal hits
-- would have been real deaths (with the friend "down", nobody is up). The 100 s clear for a lost "up" only ran when
-- B itself went down, which the friend's "down" stopped from happening.
--   1. our game, down, loses its player (a load): it is up again and the friend is told ("up" sent);
--   2. a friend's down older than DOWN_LIMIT + 10 s with nothing after it is dropped by the frame;
--   3. a fresh friend's down is kept until their "up".
local R = coop8_revive
if not (R and coop8_event_handlers and coop8_revive_player_gone) then return "FAIL: no coop8_revive_player_gone" end
local function send_in(t) for _, h in ipairs(coop8_event_handlers) do pcall(h, t) end end
local fails = {}
-- 1
local real_send, sent = coop8_send_event, {}
coop8_send_event = function(t) sent[#sent + 1] = t end
local was_t, was_pos = R.down_t, R.pos
R.downed, R.down_t, R.pos, R.near_t = true, os.clock(), nil, nil
local ok, err = pcall(coop8_revive_player_gone, os.clock())
coop8_send_event = real_send
local up_sent = false
for _, t in ipairs(sent) do if t == "up" then up_sent = true end end
if not ok then fails[#fails + 1] = "player_gone error " .. tostring(err) end
if R.downed then fails[#fails + 1] = "still down after our player was gone" end
if not up_sent then fails[#fails + 1] = "no 'up' sent (sent: " .. table.concat(sent, ",") .. ")" end
R.downed, R.near_t, R.down_t, R.pos = false, nil, was_t, was_pos
-- 2 and 3 run over a few frames
local ME = { t0 = os.clock(), phase = "stale", fails = fails }
TRLU = ME
send_in("down")
R.friend_down_t = os.clock() - 105          -- a down 105 s old, nothing after it
re.on_frame(function()
    if TRLU ~= ME or ME.result then return end
    local now = os.clock() - ME.t0
    if ME.phase == "stale" then
        if now < 0.5 then return end
        if R.friend_down then fails[#fails + 1] = "a 105 s old friend's down still held" end
        send_in("down")                       -- a fresh one
        ME.phase, ME.t1 = "fresh", now
    elseif ME.phase == "fresh" then
        if now - ME.t1 < 1.5 then return end
        if not R.friend_down then fails[#fails + 1] = "a fresh friend's down dropped" end
        send_in("up")
        if R.friend_down then fails[#fails + 1] = "'up' didn't clear the friend's down" end
        ME.result = #fails == 0 and "PASS down + player gone -> 'up' sent; a 105 s old friend's down dropped; a fresh one kept until 'up'"
            or ("FAIL " .. table.concat(fails, "; "))
    end
end)
return "running"
