-- t_ghost_load_place.lua (dev test, the friend's body built here; t_ghost_load_place.py loads this bot's save): the
-- friend's body is not placed while a load or scene change runs. The body goes with a load, and calls on it then throw
-- (its eyelids' joints, 2026-11-30; its joints posed, 2026-12-01): the aim bend, the pose and our own character's
-- parts all wait while "in play" says no or a scene transition runs. Placing it before the late update (place_body,
-- 2026-12-02) came without that check, and ahead of re.on_frame's own (no player: the body removed) - review 2026-12-02.
-- How: a late-update callback registered after the ghost's: in each frame the other callbacks skip, was the body placed
-- this frame (its last placing = this frame's moment on the draw clock, v0.5.8; before it, the frame clock's)? Counted
-- until TGLP is replaced.
if not (coop8_ghost_body_state and coop8_frame_clock) then return "FAIL t_ghost_load_place: no body functions" end
local clock = coop8_draw_clock or coop8_frame_clock
local ME = { frames = 0, skipped = 0, ready = 0, placed = 0 }
TGLP = ME
local function skipped()
    if coop8_in_play and not coop8_in_play() then return true end
    local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
    local ok, r = pcall(function() return stm and stm:call("get_isRunningTransition") end)
    return ok and r == true
end
re.on_pre_application_entry("LateUpdateBehavior", function()
    if TGLP ~= ME then return end
    ME.frames = ME.frames + 1
    if not skipped() then return end
    ME.skipped = ME.skipped + 1
    local st = coop8_ghost_body_state()
    if st.state ~= "ready" then return end
    ME.ready = ME.ready + 1
    if st.placed_t ~= nil and st.placed_t == clock() then ME.placed = ME.placed + 1 end
end)
return "running: read TGLP (frames, skipped, ready, placed)"
