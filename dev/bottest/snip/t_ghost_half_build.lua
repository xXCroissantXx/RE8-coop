-- t_ghost_half_build.lua (dev test, the friend's body built here): a build of the friend's body that stops halfway (an
-- error after its objects were made) leaves nothing behind for the next one. Found on bot A 2026-12-05: a build error
-- in every try (24 a second) left each try's objects in the scene, and the body built next took them all on as its
-- own (2436 parts); the game crashed (c0000005) a moment later.
-- The half build here: a test character like Chris (coat) whose hair entry is malformed (a number), which stops the
-- build after its meshes, animation, chains and face are set up (hair_of, read only by the build: a malformed face
-- entry stopped the asking for its files instead, and the body was never built); once one build has stopped, the
-- entry is put right.
-- PASS: the body built next is the character, with its own parts only (as many objects as it has parts).
if not (coop8_ghost_body and coop8_ghost_look_state and coop8_ghost_body_state and coop8_event_handlers and COOP8_LOOKS) then
    return "FAIL: no look functions"
end
if not coop8_ghost_body() then return "SKIP: no friend's body built here" end
local function deliver(text) for _, h in ipairs(coop8_event_handlers) do pcall(h, text) end end
local base
for _, c in ipairs(COOP8_LOOKS) do if c.key == "chris_coat" then base = c end end
if not base then return "FAIL: no Chris (coat) look" end
local fake = {}
for k, v in pairs(base) do fake[k] = v end
fake.key, fake.name, fake.hair = "t_half_build", "Test half build", 5
COOP8_LOOKS[#COOP8_LOOKS + 1] = fake
local ME = { t0 = os.clock(), before = coop8_ghost_look_state().key }
TGH = ME
deliver("look t_half_build")
re.on_frame(function()
    if TGH ~= ME or ME.result then return end
    local now = os.clock()
    local bs = coop8_ghost_body_state()
    local st = coop8_ghost_look_state()
    if not ME.stopped then
        -- a build stopped halfway: objects made, the body not built
        if bs.state == "none" and (bs.objs or 0) > 0 then
            ME.stopped, ME.left = now, bs.objs
            fake.hair = base.hair
        elseif now - ME.t0 > 12 then
            ME.result = "FAIL no build stopped halfway in 12 s (state " .. tostring(bs.state) .. ", " .. tostring(bs.objs) .. " objects)"
        end
    elseif st.built_as == "t_half_build" and bs.state ~= "none" then
        local want = #fake.parts
        if bs.objs == want then
            ME.result = string.format("PASS the body built after a half build (%d objects left by it) has its own %d parts only", ME.left, want)
        else
            ME.result = string.format("FAIL the body built after a half build has %d objects (want its %d parts; the half build left %d)",
                bs.objs, want, ME.left)
        end
    elseif now - ME.stopped > 8 then
        ME.result = "FAIL not built in 8 s after the half build (state " .. tostring(bs.state) .. ", " .. tostring(bs.objs) .. " objects)"
    end
    if ME.result then
        for i = #COOP8_LOOKS, 1, -1 do if COOP8_LOOKS[i] == fake then table.remove(COOP8_LOOKS, i) end end
        -- whatever the body has, all of it goes with this rebuild (destroy_ghost: every object it holds)
        if coop8_ghost_destroy then pcall(coop8_ghost_destroy) end
        deliver("look ethan")
        if ME.before and ME.before ~= "ethan" then deliver("look " .. ME.before) end
    end
end)
return "running: read TGH.result (a half build leaves nothing behind)"
