-- t_left_ready.lua (bot test, at the main menu; TLR.result): the host leaves the stage of The Mercenaries we are on our way to in the
-- moment our own game has just stopped playing: we stay Ready, and their next start takes us along. "Playing" is noted every
-- 0.5 s (L.was_playing), their word read every 0.2 s: one that came in between lost us our Ready, and we stayed at the menu (seen
-- once in t_mercs_stale.py, 2026-12-22). The same with the note taken already, and a plain game's end still clears Ready.
if coop8_in_play and coop8_in_play() then return "SKIP: not at the main menu" end
local L = coop8_lobby_data
local saved = { fake = coop8_session_fake, ready = L.ready, auto = L.auto_menu, keep = L.keep_ready }
TLR = { result = nil, t = os.clock(), step = 0 }
local ME, bad, out = TLR, 0, {}
local fake = { state = "joined", type = "invite", lobby = "1", owner = "1", owner_name = "Pal", peer = "1", members = 2, error = "-", chapter = "-", list = {} }
local function going() L.auto_menu = { kind = "merc", host = "Pal", params = { id = "77", stage = 0 }, t = os.clock(), press_t = os.clock() } end
local function check(what, got, want)
    if got ~= want then bad = bad + 1 end
    out[#out + 1] = (got == want and "PASS " or "FAIL ") .. what .. ": " .. tostring(got)
end
local steps = {
    { 0, function() coop8_session_fake = fake end },
    { 1.2, function() going() L.was_playing, L.ready, L.keep_ready = true, true, nil coop8_lobby_merc_change("77", nil) L.auto_menu = nil end },
    { 0.8, function() check("they left just as our game ended: still Ready", L.ready, true) end },
    { 0, function() going() L.was_playing, L.ready, L.keep_ready = false, true, nil coop8_lobby_merc_change("77", nil) L.auto_menu = nil end },
    { 0.8, function() check("they left while we sat at the title: still Ready", L.ready, true) end },
    { 0, function() L.was_playing, L.ready, L.keep_ready = true, true, nil end },
    { 0.8, function() check("a game that just ended: not Ready", L.ready, false) end },
}
re.on_frame(function()
    if TLR ~= ME or ME.result then return end
    local s = steps[ME.step + 1]
    if not s then
        coop8_session_fake, L.ready, L.auto_menu, L.keep_ready = saved.fake, saved.ready, saved.auto, saved.keep
        ME.result = (bad == 0 and "TLR PASS " or "TLR FAIL " .. bad .. " ") .. table.concat(out, " | ") return
    end
    if os.clock() - ME.t < s[1] then return end
    ME.t, ME.step = os.clock(), ME.step + 1
    local ok, e = pcall(s[2])
    if not ok then ME.result = "TLR FAIL step " .. ME.step .. ": " .. tostring(e) end
end)
return "running"
