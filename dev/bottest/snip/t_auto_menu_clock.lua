-- t_auto_menu_clock.lua (dev test, one frame): the host leaves a stage of The Mercenaries and starts the next while our game is on its way to
-- the main menu (2026-12-24, 5 of 14 runs of t_mercs_stale.py: "not back at the main menu in time, given up" in the very frame the way was
-- noted, and their next start was ignored: noted with the clock, looked at with the frame's older time). A way noted later in the frame
-- stays; one that has taken too long, or whose session is gone, is over.
local L = coop8_lobby_data
if not (L and L.auto_step) then return "FAIL t_auto_menu_clock: no step to test" end
local saved, auto = coop8_session_fake, L.auto_menu
local fake = { state = "joined", type = "invite", lobby = "1", owner = "1", owner_name = "Pal", peer = "1", members = 2, error = "-", chapter = "-", list = {} }
local bad = {}
local function kept(what, t, state, want)
    fake.state = state
    coop8_session_fake = fake
    local frame = os.clock()
    L.auto_menu = { kind = "merc", wait = true, host = "Pal", t = frame + t, press_t = frame + 1000 }
    local ok, e = pcall(L.auto_step, frame - 0.005)
    if not ok then bad[#bad + 1] = what .. ": " .. tostring(e) elseif (L.auto_menu ~= nil) ~= want then bad[#bad + 1] = what end
end
kept("noted this very frame: dropped", 0, "joined", true)
kept("on its way for 5 s: dropped", -5, "joined", true)
kept("on its way for 5 min: kept", -300, "joined", false)
kept("the session is gone: kept", 0, "none", false)
coop8_session_fake, L.auto_menu = saved, auto
return #bad == 0 and "PASS t_auto_menu_clock" or "FAIL t_auto_menu_clock: " .. table.concat(bad, "; ")
