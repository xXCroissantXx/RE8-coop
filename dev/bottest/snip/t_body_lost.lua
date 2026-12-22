-- t_body_lost.lua (dev test, review 2026-12-21): a friend's body that goes away while we stay in play (its folder let
-- go of) is noticed, and built again; before, the script went on calling the destroyed body and the friend stayed
-- invisible. The test destroys the body's objects itself. Needs the friend's body shown. Answers "running", then
-- TBL.result.
if not coop8_ghost_there then return "FAIL coop8_ghost_there missing" end
local root, shown = coop8_ghost_body()
if not root then return "SKIP no friend's body here" end
local ME = { t0 = os.clock(), old = root:get_address() }
TBL = ME
root:call("destroy", root)
re.on_frame(function()
    if TBL ~= ME or ME.result then return end
    local t = os.clock() - ME.t0
    local now, vis = coop8_ghost_body()
    local st = coop8_ghost_body_state()
    if t > 0.2 and now and now:get_address() ~= ME.old and st.state == "ready" then
        ME.result = string.format("PASS body built again and ready %.1f s after it was lost (shown %s)", t, tostring(vis))
    elseif t > 20 then ME.result = "FAIL no body 20 s after it was lost: state " .. tostring(st.state) end
end)
return "running"
