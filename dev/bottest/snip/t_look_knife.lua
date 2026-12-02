-- t_look_knife.lua (dev test, the friend's body built here): a character with clips of its own (Rose: her bank has
-- weapon types 0, 100, 115 and 200) plays Ethan's for a type it hasn't - the knife's, 30 - and shows. Found by the suite
-- 2026-12-02: with the friend holding the knife, the body as Rose never got ready - no bank at all after the switch,
-- built again every 20 s ("animation bank never loaded") - so it never showed, nor her hair, nor her gun (v0.5.6 too).
-- PASS: built as Rose, then a second later the arms asked for under type 30: within 3 s the body has banks under
-- type 30, and shows.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
if not (coop8_ghost_body and coop8_ghost_look_state and coop8_ghost_upper and coop8_event_handlers) then return "FAIL: no look functions" end
if not coop8_ghost_body() then return "SKIP: no friend's body built here" end
local function deliver(text) for _, h in ipairs(coop8_event_handlers) do pcall(h, text) end end
local ME = { t0 = os.clock(), phase = "build" }
TLK = ME
deliver("look rose")
re.on_frame(function()
    if TLK ~= ME or ME.result then return end
    local now = os.clock()
    local st = coop8_ghost_look_state()
    local g, shown = coop8_ghost_body()
    local m = g and safe(g.call, g, "getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
    local act = m and safe(m.call, m, "getActiveMotionBankCount") or 0
    local tbt = m and safe(m.call, m, "get_TargetBankType")
    if ME.phase == "build" then
        if st.built_as == "rose" then ME.phase, ME.t1 = "wait", now
        elseif now - ME.t0 > 12 then ME.result = "FAIL the body wasn't built as Rose in 12 s (built as " .. tostring(st.built_as) .. ")" end
    elseif ME.phase == "wait" then
        -- a second after it was built (in the same frame, the switch found Ethan's bank still there)
        if now - ME.t1 > 1.0 then ME.phase, ME.t2 = "knife", now coop8_ghost_upper(2001, 30) end
    elseif now - ME.t2 > 1.0 and tbt == 30 and act > 0 and shown then
        ME.result = string.format("PASS Rose's body under the knife's type: %d banks, shown", act)
    elseif now - ME.t2 > 3 then
        ME.result = string.format("FAIL Rose's body under the knife's type: %d banks, type %s, shown %s (want banks, 30, shown)",
            act, tostring(tbt), tostring(shown))
    end
    if ME.result then deliver("look ethan") end
end)
return "running: read TLK.result (Rose's body under the knife's type)"
