-- grab_rec.lua (dev, read-only): every grab of this copy's player by an enemy, start to end: GRAB = { n, t0, id, name
-- (the grab's event object, ch1300gNN), intr (s in, when the game first let it be interrupted), holder (the game's
-- permit holder is it) }, GRAB_LOG = finished ones. Each enemy has ~14 app.GrappleEventController children; the
-- one at work has a grappleRequester (the enemy) and a grappleOpponent (the player).
_G.GRAB, _G.GRAB_LOG, _G.GRAB_ERR = nil, {}, nil
local list, list_t = {}, -10
_G.GRAB_TICK = function()
    local now = os.clock()
    if now - list_t > 1.0 and not GRAB then
        list_t = now
        local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
        local a = sc:call("findComponents(System.Type)", sdk.typeof('app.GrappleEventController'))
        local ok, el = pcall(function() return a:get_elements() end)
        list = ok and el or {}
    end
    local me = B.player()
    local jack = me:call('getComponent(System.Type)', sdk.typeof('via.motion.Motion')):call('getLayer', 0):call('get_Jacked') == true
    local c, req
    for _, g in ipairs(list) do
        local op = g:get_field('<grappleOpponent>k__BackingField')
        if op and op:get_address() == me:get_address() then c, req = g, g:get_field('<grappleRequester>k__BackingField') break end
    end
    if c and req and jack and not GRAB then
        local id
        for i, e in pairs(coop8_enemies.tracked) do if e.go:get_address() == req:get_address() then id = i end end
        GRAB = { n = #GRAB_LOG + 1, t0 = now, id = id or '?', name = c:call('get_GameObject'):call('get_Name'), h = c }
    end
    if GRAB then
        if GRAB.h:get_field('<isInterruptable>k__BackingField') == true then GRAB.intr = GRAB.intr or (now - GRAB.t0) end
        local apm = sdk.get_managed_singleton('app.AttackPermitManager')
        local h = apm and apm:get_field('PlayerGrapplePermitHolder')
        if h and h:get_address() == GRAB.h:get_address() then GRAB.holder = true end
        if not jack then
            GRAB.dur, GRAB.h = now - GRAB.t0, nil
            GRAB_LOG[#GRAB_LOG + 1] = GRAB
            GRAB = nil
        end
    end
end
if not _G.GRAB_HOOKED then
    _G.GRAB_HOOKED = true
    re.on_application_entry('UpdateBehavior', function() local ok, e = pcall(_G.GRAB_TICK) if not ok then _G.GRAB_ERR = tostring(e) end end)
end
return 'recording grabs'
