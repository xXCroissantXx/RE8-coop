-- coop8_hide.lua: House Beneviento's baby (em1380) and players who hide from it (2026-12-29)
-- The game's own hiding: a cabinet, the office desk, the bed. Once in, the game marks its player (app.PlayerStatus.isHideShelf, set by the
-- hiding place's tree), and that player's own zones tell the baby of THAT game where to search. The other game knows nothing of it. With two
-- players that went wrong twice (bots 2026-12-29):
--   * whoever is nearer is hunted (coop8_enemies.lua), hidden or not: it stood at the cabinet and left the friend in the open alone;
--   * it takes itself away once it may and its own game's player is more than SuspendDistance off (Em1380Core.updateEraseTimer). Each game
--     asked only for its own player: the friend was held by a baby the other could no longer see.
--   * with our player down in its grab it stood over them for good (it waits for a Game Over that co-op puts off).
-- So: a hidden player it doesn't know of counts as far away (the friend's game runs it then, and it hunts them); both hidden: it stays with
-- the one it hunted, searches and gives up as in the game; it goes away only when it is far from every player; and it lets a downed
-- player go, no longer sees them, and hunts the one still standing.
--   ehide <1|0>      our player is hidden and it doesn't know where / out again (said again every SAY_EVERY s while it holds,
--                    and "0" once when it comes out: a friend who has said it knows the word)
-- Rose's mannequins in the dolls' house (em1401, "Daruma-san": red light, green light) stand still while they're looked at (em1400, of the same class, only wander). Each game asked its own camera only:
-- one the friend's game runs came on under our very eyes. Now each player's game says which copies it is looking at:
--   esee <1|0> <id>  we look at it (again every SEE_AGAIN s while we do) / we looked away
-- and the game that runs it takes that for its own player's look (Em1400Think.isCameraInSight).
-- SAFETY RULE (coop8_enemies.lua): only enemies confirmed by E.confirm are touched; pcall around every game call.
local GEN = (coop8_hide_gen or 0) + 1
coop8_hide_gen = GEN
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local function say(s) if log and log.info then log.info("[coop8_hide] " .. s) end end
coop8_hide = coop8_hide or {}
local H = coop8_hide
local FAR, SAY_EVERY, GOOD_S, LOOK_EVERY, HOLD_S, BITE_S, ASK_S = 1000.0, 5.0, 12.0, 0.2, 2.0, 1.5, 1.0
local SEE_AGAIN, SEE_GOOD, SEE_HOLD = 1.0, 2.5, 0.4
if coop8_slot_fields then coop8_slot_fields("hide", H, { "friend_t", "knows", "sees" }, function() return {} end) end
if coop8_ev_words then coop8_ev_words(coop8_ev_any, "ehide esee") end

-- Pure ---------------------------------------------------------------------------------------------------------
function coop8_hide_seeks(id) return tostring(id):find("/em1380", 1, true) ~= nil end
-- hidden from it: s = { hid, runs = this game runs it, lost = it lost our player, busy = it attacks or holds them }
function coop8_hide_lost(s)
    if s.hid ~= true then return false end
    if not s.runs then return true end
    return s.lost == true and s.busy ~= true
end
-- the distances the usual rule (nearest) is asked with, and "stay": nobody takes it over
function coop8_hide_dists(d_me, d_friend, we_hid, friend_hid)
    if we_hid and friend_hid then return d_me, d_friend, true end
    return d_me + (we_hid and FAR or 0), d_friend + (friend_hid and FAR or 0), false
end
-- the same on the host's table with three or more (coop8_enemies_assign): ps[slot] = { d, down, hid, held }, cur = who runs it, lacks = the
-- slots whose game hasn't got it out
function coop8_hide_players(ps, cur, lacks)
    local open = false
    for k, p in pairs(ps) do if not p.hid and not p.down and not (lacks and lacks[k]) then open = true end end
    for k, p in pairs(ps) do
        if open and p.hid then p.d = p.d + FAR end
        if not open and k == cur and not p.down then p.held = true end
    end
end
-- may it take itself away? ds = how far each player is (those who are here), limit = the game's own distance
function coop8_hide_may_go(ds, limit)
    for _, d in ipairs(ds) do if d <= limit then return false end end
    return true
end
-- our own hiding, for the usual rule: only with a friend who knows of it (an older version goes by distance alone, and both would follow)
function coop8_hide_ours(lost, knows) return lost == true and knows == true end
-- our player down in its grab: s = { down = for how long, held = it has them, standing = a friend stands, copy = the friend's game runs it,
-- asked = how long ago it was told }: does it let go now
function coop8_hide_lets_go(s)
    return s.down ~= nil and s.down >= BITE_S and s.held == true and s.standing == true and not s.copy and (s.asked == nil or s.asked >= ASK_S)
end
-- told twice and it has them still (once it stood in its bite for good, bots 2026-12-30): its bite is ended from its own side too
function coop8_hide_harder(asks) return (asks or 0) >= 3 end
-- a player who's down isn't seen by it while a friend stands (it bit again within a frame or two of letting go; blind to them it walks off
-- at once, and the friend's game takes it: bots 2026-12-29)
function coop8_hide_unseen(down, standing) return down == true and standing == true end
function coop8_hide_friend(said_t, now) return said_t ~= nil and now - said_t < GOOD_S end

function coop8_hide_stares(id) return tostring(id):find("/em140%d") ~= nil end
-- is our look at it to be said: last = { on, t } as last said (seen: when it was last looked at), or nil. A look away is said once it has
-- lasted a moment: one at the picture's edge comes and goes
function coop8_hide_see_say(last, seen, now)
    if last == nil then return seen == true end
    if not seen and last.on then return now - (last.seen or last.t) >= SEE_HOLD end
    if seen ~= last.on then return true end
    return seen == true and now - last.t >= SEE_AGAIN
end
function coop8_hide_see_fresh(t, now) return t ~= nil and now - t < SEE_GOOD end

-- In the game --------------------------------------------------------------------------------------------------
local stat = { at = nil, st = nil }
local function status()
    local pm = sdk.get_managed_singleton("app.PropsManager")
    local go = pm and safe(pm.get_field, pm, "<Player>k__BackingField")
    if not go then return nil end
    local at = go:get_address()
    if stat.at ~= at or stat.st == nil then
        stat.at, stat.st = at, nil
        for _, c in ipairs(safe(coop8_elements, safe(go.call, go, "get_Components")) or {}) do
            local st = safe(c.call, c, "get_playerstatus")
            if st then stat.st = st break end
        end
    end
    return stat.st, go
end
-- (lying under the bed counts by itself: the bed's own hiding zone is switched off for much of the chase, bots 2026-12-29)
function coop8_hide_hidden()
    local st = status()
    return st ~= nil and (safe(st.call, st, "get_isHideShelf") == true or safe(st.call, st, "get_isProne") == true)
end
function coop8_hide_we() return coop8_hide_ours(H.lost, H.knows) end
function coop8_hide_we_lost() return H.lost == true end         -- (the host's table: everybody goes by the host's word)
function coop8_hide_they() return coop8_hide_friend(H.friend_t, os.clock()) end

local function field(o, k) return o and safe(o.get_field, o, "<" .. k .. ">k__BackingField") end
-- what it knows of our player, in the game that runs it
local function knows(e)
    local th = safe(e.up.call, e.up, "get_think")
    local m = th and safe(th.get_field, th, "Memory")
    return field(m, "hasLostPlayer") == true
end
-- it stays while it is near any player, and a copy for as long as the friend's game has it
local function keep(e, copy, p, me, friends)
    local core = safe(e.up.call, e.up, "get_characterCore")
    if not core then return end
    local dir = safe(core.get_field, core, "MyDirective")
    local limit = dir and safe(dir.get_field, dir, "SuspendDistance") or 15.0
    local ds = {}
    for _, q in ipairs(friends) do ds[#ds + 1] = math.sqrt((q.x - p.x) ^ 2 + (q.y - p.y) ^ 2 + (q.z - p.z) ^ 2) end
    if me then ds[#ds + 1] = math.sqrt((me.x - p.x) ^ 2 + (me.y - p.y) ^ 2 + (me.z - p.z) ^ 2) end
    if not copy and coop8_hide_may_go(ds, limit) then return end
    local t = safe(core.get_field, core, "SuspendTimer")
    if t and t < HOLD_S then core:set_field("SuspendTimer", HOLD_S) end
end
local function seen(E)
    for k, x in pairs(E and E.tracked or {}) do if coop8_hide_seeks(k) and not x.dead then return x, k end end
end
-- it holds somebody (its bite isn't on its own list of grabs: its body is tied to the bite's scene instead)
local function holds(E, e)
    local l0 = E.layer0 and safe(E.layer0, e.go)
    return l0 ~= nil and safe(l0.call, l0, "get_Jacked") == true or safe(E.in_own_grab, e) == true
end
-- our player down in its grab: it goes for the friend
local function down_in_it(E, e, id, copy, now, standing)
    local down = coop8_revive ~= nil and coop8_revive.downed == true
    H.down_t = down and (H.down_t or now) or nil
    H.unseen = coop8_hide_unseen(down, standing)
    if not down then H.asked, H.asks = nil, nil return end
    if coop8_hide_lets_go({ down = now - H.down_t, held = holds(E, e), standing = standing, copy = copy, asked = H.asked and now - H.asked }) then
        H.asked, H.asks = now, (H.asks or 0) + 1
        E.rescue[id] = { why = "our player is down: the baby lets go", hard = coop8_hide_harder(H.asks) }
    end
end
if not coop8_hide_hooked then
    coop8_hide_hooked = true
    local m = sdk.find_type_definition("app.Em1380.Em1380Think")
    m = m and m:get_method("playerVisible")
    if m then
        sdk.hook(m, function() end, function(r)
            local h = coop8_hide
            if h and h.unseen and coop8_revive and coop8_revive.downed then return sdk.to_ptr(0) end
            return r
        end)
    else say("no playerVisible in this game") end
end
local function look(now)
    local E = coop8_enemies
    local e, id = seen(E)
    if e then
        if E.confirm and E.confirm(now) then H.sure_t = now e, id = seen(E)
        elseif now - (H.sure_t or -100) < 1.0 then return               -- (one look that couldn't confirm it: as it was)
        else e, id = nil, nil end
    end
    local friends, standing = {}, false
    for _, f in ipairs(coop8_friends_here and coop8_friends_here(now) or {}) do
        if not (coop8_friend_apart and coop8_friend_apart(f.k)) then
            friends[#friends + 1] = { x = f.s.px, y = f.s.py, z = f.s.pz }
            local was = coop8_use and coop8_use(f.k)
            if not coop8_enemies_friend_down(E and E.friend_down_t, now) then standing = true end
            if coop8_use then coop8_use(was) end
        end
    end
    if #friends == 0 then H.said = nil end
    if not e then H.unseen = false end
    if not e and not H.said then H.lost, H.said = false, nil return end
    local playing = coop8_in_play == nil or coop8_in_play() == true
    local lost = false
    -- (not only in play and outside scenes: a player who's down is in neither for sure)
    if e then down_in_it(E, e, id, E.puppets[id] ~= nil and E.puppets[id].e == e, now, standing) end
    if e and playing and not (coop8_event_running and coop8_event_running(now)) then
        local _, go = status()
        local copy = E.puppets[id] ~= nil and E.puppets[id].e == e
        local tr = go and safe(go.call, go, "get_Transform")
        local et = safe(e.go.call, e.go, "get_Transform")
        local p = et and safe(et.call, et, "get_Position")
        if p and #friends > 0 then keep(e, copy, p, tr and safe(tr.call, tr, "get_Position"), friends) end
        lost = coop8_hide_lost({ hid = coop8_hide_hidden(), runs = not copy, lost = not copy and knows(e),
            busy = not copy and holds(E, e) })
    end
    if lost ~= (H.lost == true) then say(lost and "our player is hidden from it" or "our player is out again, or it knows where") end
    H.lost = lost
    if #friends > 0 and coop8_send_event and (lost ~= H.said or lost and now - (H.said_t or -100) > SAY_EVERY) then
        coop8_send_event("ehide " .. (lost and "1" or "0"))
        H.said, H.said_t = lost, now
    end
end
-- the mannequins: ours that a friend looks at (H.watched, by their Think's address), and our look at the friends' ones
if not coop8_hide_see_hooked then
    coop8_hide_see_hooked = true
    local m = sdk.find_type_definition("app.Em1400.Em1400Think")
    m = m and m:get_method("isCameraInSight")
    if m then
        sdk.hook(m, function(a) thread.get_hook_storage().th = sdk.to_int64(a[2]) end, function(r)
            local h = coop8_hide
            if h and h.watched and not h.asking and h.watched[thread.get_hook_storage().th] then return sdk.to_ptr(1) end
            return r
        end)
    else say("no isCameraInSight in this game") end
end
local function stare(now)
    local E = coop8_enemies
    local any, out = false, {}
    for id in pairs(E and E.tracked or {}) do if coop8_hide_stares(id) then any = true break end end
    if not any then H.watched, H.looks = nil, nil return end
    if not (E.confirm and E.confirm(now)) then return end
    local w, L = {}, H.looks or {}
    local fs = coop8_friends_here and coop8_friends_here(now) or {}
    local busy = coop8_event_running and coop8_event_running(now) or coop8_in_play ~= nil and not coop8_in_play()
    for id, e in pairs(E.tracked) do
        if coop8_hide_stares(id) and not e.dead then
            local th = safe(e.up.call, e.up, "get_think")
            local seen = false
            if th and E.puppets[id] ~= nil and E.puppets[id].e == e then
                H.asking = true
                seen = not busy and safe(th.call, th, "isCameraInSight") == true
                H.asking = false
            elseif th then
                for _, f in ipairs(fs) do
                    local was = coop8_use and coop8_use(f.k)
                    if H.sees and coop8_hide_see_fresh(H.sees[id], now) then w[th:get_address()] = true end
                    if coop8_use then coop8_use(was) end
                end
            end
            if #fs > 0 and coop8_send_event and coop8_hide_see_say(L[id], seen, now) then
                out[#out + 1] = "esee " .. (seen and "1 " or "0 ") .. id
                L[id] = { on = seen, t = now }
            end
            if seen and L[id] then L[id].seen = now end
        end
    end
    if #out > 0 then coop8_send_events(out) end
    H.watched, H.looks = w, L
end
coop8_event_handlers = coop8_event_handlers or {}
coop8_event_handlers[#coop8_event_handlers + 1] = function(text)
    if coop8_hide_gen ~= GEN then return end
    local w = tostring(text):match("^ehide ([01])$")
    if w then H.knows = true H.friend_t = w == "1" and os.clock() or nil end
    local on, id = tostring(text):match("^esee ([01]) (%S+)$")
    if on and coop8_hide_stares(id) then H.sees = H.sees or {} H.sees[id] = on == "1" and os.clock() or nil end
end
coop8_resync_providers = coop8_resync_providers or {}
coop8_resync_providers[#coop8_resync_providers + 1] = function()
    if coop8_hide_gen ~= GEN or H.said == nil then return nil end
    return { "ehide " .. (H.lost and "1" or "0") }
end
local errs, last = 0, nil
re.on_pre_application_entry("UpdateBehavior", function()
    if coop8_hide_gen ~= GEN then return end
    local now = os.clock()
    if last and now >= last and now - last < LOOK_EVERY then return end
    last = now
    local ok, err = pcall(look, now)
    if not ok and errs < 5 then errs = errs + 1 say("error: " .. tostring(err)) end
    ok, err = pcall(stare, now)
    if not ok and errs < 5 then errs = errs + 1 H.asking = false say("error: " .. tostring(err)) end
end)
say("ready")
