-- t_ghost_rebuild_stance.lua (dev test, the friend's body built here): a body built again starts with no stance of its
-- own. The legs' clip memory (G.stance, and G.walk_t: since when a jogging body's friend walks) outlived the body it
-- described (review 2026-12-02): with "jog" kept, the new body jogged on for STANCE_HOLD while the friend walked, and its
-- first clip was blended and held as a change of direction in the old body's stance, not as a change of stance.
-- How: a full-body action puts the body in stance "action" (coop8_ghost_legs; the crouch clip, the friend standing);
-- the action is let go and the body removed as a load does (coop8_ghost_destroy): no stance, no walk time left.
-- The body is then waited for until it is back.
if not (coop8_ghost_body and coop8_ghost_legs and coop8_ghost_destroy and coop8_ghost_body_state) then
    return "FAIL t_ghost_rebuild_stance: no body functions"
end
if not coop8_ghost_body() or coop8_ghost_body_state().state ~= "ready" then return "SKIP t_ghost_rebuild_stance: no friend's body ready here" end
local ME = { t0 = os.clock(), phase = "action" }
TGRS = ME
coop8_ghost_legs(12)
re.on_frame(function()
    if TGRS ~= ME or ME.phase == "done" then return end
    local now = os.clock()
    local st = coop8_ghost_body_state()
    if ME.phase == "action" then
        if st.stance == "action" then
            ME.old = coop8_ghost_body():get_address()
            coop8_ghost_legs(nil)
            coop8_ghost_destroy()
            local a = coop8_ghost_body_state()
            ME.ok = a.stance == nil and a.walk_t == nil
            ME.after = string.format("stance %s, walk time %s", tostring(a.stance), tostring(a.walk_t))
            ME.phase, ME.t1 = "rebuild", now
        elseif now - ME.t0 > 3 then
            coop8_ghost_legs(nil)
            ME.phase, ME.result = "done", "FAIL t_ghost_rebuild_stance: the body never took the action (stance " .. tostring(st.stance) .. ")"
        end
    elseif ME.phase == "rebuild" then
        local root = coop8_ghost_body()
        local back = root ~= nil and root:get_address() ~= ME.old and st.state == "ready"
        if back or now - ME.t1 > 25 then
            ME.phase = "done"
            ME.result = string.format("%s t_ghost_rebuild_stance: right after the body was removed: %s (want nil, nil); body back: %s",
                (ME.ok and back) and "PASS" or "FAIL", ME.after, back and string.format("in %.1f s", now - ME.t1) or "not in 25 s")
        end
    end
end)
return "running: read TGRS.result"
