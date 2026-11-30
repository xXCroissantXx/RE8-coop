-- t_look_rebuild.lua (dev test, the friend's body built here): the friend's look outlives their body. A load builds
-- the body again (coop8_ghost_destroy stands in for one here); once it is back and ready, it wears the friend's
-- character again without them sending it again. Look put back to Ethan after.
local function deliver(text) for _, h in ipairs(coop8_event_handlers or {}) do pcall(h, text) end end
if not (coop8_ghost_body and coop8_ghost_look_state and coop8_ghost_destroy) then return "FAIL: no look functions" end
if not coop8_ghost_body() then return "SKIP: no friend's body built here" end
local ME = { t0 = os.clock(), phase = "dress" }
TLB = ME
deliver("look heisenberg")
re.on_frame(function()
    if TLB ~= ME or ME.result then return end
    local now = os.clock()
    local st = coop8_ghost_look_state()
    local root = coop8_ghost_body()
    if ME.phase == "dress" then
        if st.dressed and st.key == "heisenberg" then
            ME.old = root and root:get_address()
            coop8_ghost_destroy()
            ME.phase, ME.t1 = "rebuild", now
        elseif now - ME.t0 > 10 then
            deliver("look ethan")
            ME.result = "FAIL heisenberg never dressed before the rebuild"
        end
    elseif ME.phase == "rebuild" then
        local new = root and root:get_address()
        if new and new ~= ME.old and st.dressed and st.key == "heisenberg" and #st.objs == #coop8_look_by_key("heisenberg").parts then
            deliver("look ethan")
            ME.result = string.format("PASS body built again and dressed as heisenberg again in %.1f s (%d parts)", now - ME.t1, #st.objs)
        elseif now - ME.t1 > 20 then
            deliver("look ethan")
            ME.result = string.format("FAIL 20 s after the rebuild: body %s, key %s, dressed %s, %d parts",
                new and (new ~= ME.old and "new" or "old") or "none", tostring(st.key), tostring(st.dressed), #st.objs)
        end
    end
end)
return "running: dress as heisenberg, rebuild the body"
