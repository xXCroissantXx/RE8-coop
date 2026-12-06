-- t_look_knife_hold.lua (dev test, the friend's body built here): the friend as Chris holding the knife - not aiming,
-- not swinging - shows it held the way they see themselves in third person (their game plays Ethan's knife clips under
-- the Chris drawn there): the knife hand up in front of the chest, the other hand down. Chris's own knife idle (his
-- bank's type 30 ReadyIdle 2001) is his fighting guard, both fists up at the chest (owner 2026-12-05, from the friend's
-- video: "my character is always in a fighting stance when he has the knife out"; bots: his left hand 1.40 m up, the
-- player's own 0.90). Aiming with it stays his own clip (owner 2026-11-30: "Use their own animations", for the
-- clipping when aiming or swinging).
-- PASS: built as Chris (coat), the arms asked for the knife's ReadyIdle 2001 under type 30: within 3 s the clip plays
-- (frames moving, the layer in full), the left hand below 1.1 m and the right one at the chest (1.2 - 1.6 m), in front;
-- then AimIdle 2101 under type 30 plays from his own bank (the layer's bank id 0, the body's bank his); then a weapon
-- he has no clips of his own for (the sniper rifle's 140: the body goes to Ethan's bank) and the knife again: held as
-- the first time.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
if not (coop8_ghost_body and coop8_ghost_look_state and coop8_ghost_upper and coop8_event_handlers) then return "FAIL: no look functions" end
if not coop8_ghost_body() then return "SKIP: no friend's body built here" end
local function deliver(text) for _, h in ipairs(coop8_event_handlers) do pcall(h, text) end end
-- a joint's place in the body's own frame (x to the side, y up, z forward), m
local function local_pos(g, name)
    local tr = g:call("get_Transform")
    local j = safe(tr.call, tr, "getJointByName", name)
    if not j then return nil end
    local p, p0 = j:call("get_Position"), tr:call("get_Position")
    return tr:call("get_Rotation"):conjugate() * Vector3f.new(p.x - p0.x, p.y - p0.y, p.z - p0.z)
end
local function fmt(v) return v and string.format("%.2f/%.2f/%.2f", v.x, v.y, v.z) or "?" end
local ME = { t0 = os.clock(), phase = "build", before = coop8_ghost_look_state().key }
TKH = ME
deliver("look chris_coat")
re.on_frame(function()
    if TKH ~= ME or ME.result then return end
    local now = os.clock()
    local st = coop8_ghost_look_state()
    local g = coop8_ghost_body()
    local m = g and safe(g.call, g, "getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
    local l1 = m and safe(m.call, m, "getLayer", 1)
    if ME.phase == "build" then
        if st.built_as == "chris_coat" then ME.phase, ME.t1 = "wait", now
        elseif now - ME.t0 > 12 then ME.result = "FAIL the body wasn't built as Chris (coat) in 12 s (built as " .. tostring(st.built_as) .. ")" end
    elseif ME.phase == "wait" then
        -- a second after it was built (as t_look_knife: the clips set up)
        if now - ME.t1 > 1.0 then ME.phase, ME.t2 = "hold", now coop8_ghost_upper(2001, 30) end
    elseif (ME.phase == "hold" or ME.phase == "again") and l1 and now - ME.t2 > 1.0 then
        local id, frame = safe(l1.call, l1, "get_MotionID"), safe(l1.call, l1, "get_Frame")
        local endf, w = safe(l1.call, l1, "get_EndFrame") or 0, safe(l1.call, l1, "get_BlendRate") or 0
        if not ME.f1 then ME.f1, ME.ft = frame, now return end
        if now - ME.ft < 0.3 then return end
        local lh, rh = local_pos(g, "L_Hand"), local_pos(g, "R_Hand")
        ME.got = string.format("clip %s, frames %s -> %s of %s, weight %.2f, left hand %s, right hand %s", tostring(id),
            tostring(ME.f1 and math.floor(ME.f1)), tostring(frame and math.floor(frame)), tostring(endf), w, fmt(lh), fmt(rh))
        local plays = id == 2001 and endf > 0 and frame ~= ME.f1 and w > 0.9
        if plays and lh and rh and lh.y < 1.1 and rh.y > 1.2 and rh.y < 1.6 and rh.z > 0.15 then
            if ME.phase == "again" then
                ME.result = "PASS Chris holding the knife: " .. ME.held .. "; aiming (2101) from his own bank; held again after the sniper rifle: " .. ME.got
            else
                ME.held = ME.got
                ME.phase, ME.t3 = "aim", now
                coop8_ghost_upper(2101, 30)
            end
        elseif now - ME.t2 > 3.0 then
            ME.result = "FAIL the knife held (2001 under 30" .. (ME.phase == "again" and ", after the sniper rifle" or "") .. "): " .. ME.got ..
                " (want it playing, the left hand below 1.1 m, the right at 1.2-1.6 m, in front)"
        else ME.f1 = nil end
    elseif ME.phase == "aim" and l1 and now - ME.t3 > 0.6 then
        local id, bank = safe(l1.call, l1, "get_MotionID"), safe(l1.call, l1, "get_MotionBankID")
        local a = safe(m.call, m, "get_MotionBankAsset")
        local path = a and safe(a.call, a, "get_ResourcePath") or "?"
        if id == 2101 and bank == 0 and tostring(path):lower():find("ch01_2100bank", 1, true) then
            ME.phase, ME.t4 = "other", now
            coop8_ghost_upper(2001, 140)
        else
            ME.result = string.format("FAIL Chris aiming the knife: clip %s from bank id %s of %s (want 2101, bank id 0 of his own ch01_2100bank)",
                tostring(id), tostring(bank), tostring(path))
        end
    elseif ME.phase == "other" and now - ME.t4 > 0.6 then
        ME.phase, ME.t2, ME.f1 = "again", now, nil
        coop8_ghost_upper(2001, 30)
    end
    if ME.result then
        -- built again (the friend's own arm pose goes on the new body, coop8_weapons.lua), as the friend was
        deliver("look ethan")
        if ME.before and ME.before ~= "ethan" then deliver("look " .. ME.before) end
    end
end)
return "running: read TKH.result (Chris holding the knife)"
