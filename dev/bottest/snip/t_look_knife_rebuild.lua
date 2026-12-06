-- t_look_knife_rebuild.lua (dev test, the friend's body built here): Chris holding the knife as the player sees
-- themselves (t_look_knife_hold) on every body built again - a load, a character picked, a join each build a new one.
-- Found on the bots 2026-12-05: the list those poses come from was kept with a plain add_ref, which REFramework let go
-- within a second of the first body; it went with that body, and every body built after it held the knife in Chris's
-- own fighting guard again.
-- PASS: three times, the body built as Ethan then as Chris (coat), and the arms asked for the knife's ReadyIdle 2001
-- under type 30: within 3 s the clip plays (the layer in full) with the left hand below 1.1 m.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
if not (coop8_ghost_body and coop8_ghost_look_state and coop8_ghost_upper and coop8_event_handlers) then return "FAIL: no look functions" end
if not coop8_ghost_body() then return "SKIP: no friend's body built here" end
local function deliver(text) for _, h in ipairs(coop8_event_handlers) do pcall(h, text) end end
local function left_hand_y(g)
    local tr = g:call("get_Transform")
    local j = safe(tr.call, tr, "getJointByName", "L_Hand")
    if not j then return nil end
    local p, p0 = j:call("get_Position"), tr:call("get_Position")
    return (tr:call("get_Rotation"):conjugate() * Vector3f.new(p.x - p0.x, p.y - p0.y, p.z - p0.z)).y
end
local ROUNDS = 3
local ME = { round = 1, phase = "ethan", t = os.clock(), before = coop8_ghost_look_state().key, got = {} }
TKR = ME
deliver("look ethan")
re.on_frame(function()
    if TKR ~= ME or ME.result then return end
    local now = os.clock()
    local st = coop8_ghost_look_state()
    local g = coop8_ghost_body()
    if ME.phase == "ethan" then
        if st.built_as == "ethan" and g then ME.phase, ME.t = "chris", now deliver("look chris_coat")
        elseif now - ME.t > 12 then ME.result = "FAIL round " .. ME.round .. ": not built as Ethan in 12 s" end
    elseif ME.phase == "chris" then
        if st.built_as == "chris_coat" and g then ME.phase, ME.t = "wait", now
        elseif now - ME.t > 12 then ME.result = "FAIL round " .. ME.round .. ": not built as Chris (coat) in 12 s" end
    elseif ME.phase == "wait" then
        if now - ME.t > 1.0 then ME.phase, ME.t = "hold", now coop8_ghost_upper(2001, 30) end
    elseif ME.phase == "hold" and g and now - ME.t > 1.0 then
        local m = safe(g.call, g, "getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
        local l1 = m and safe(m.call, m, "getLayer", 1)
        local id = l1 and safe(l1.call, l1, "get_MotionID")
        local w = l1 and safe(l1.call, l1, "get_BlendRate") or 0
        local y = left_hand_y(g)
        local line = string.format("round %d: clip %s, weight %.2f, left hand %s m", ME.round, tostring(id), w, y and string.format("%.2f", y) or "?")
        if id == 2001 and w > 0.9 and y and y < 1.1 then
            ME.got[#ME.got + 1] = line
            if ME.round >= ROUNDS then
                ME.result = "PASS the knife held on every body built again: " .. table.concat(ME.got, "; ")
            else
                ME.round, ME.phase, ME.t = ME.round + 1, "ethan", now
                deliver("look ethan")
            end
        elseif now - ME.t > 3.0 then
            ME.result = "FAIL " .. line .. " (want 2001 in full, the left hand below 1.1 m)" ..
                (#ME.got > 0 and "; before: " .. table.concat(ME.got, "; ") or "")
        end
    end
    if ME.result then
        deliver("look ethan")
        if ME.before and ME.before ~= "ethan" then deliver("look " .. ME.before) end
    end
end)
return "running: read TKR.result (the knife held on bodies built again)"
