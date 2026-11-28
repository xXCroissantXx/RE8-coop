import io, os
HERE = os.path.dirname(os.path.abspath(__file__))
p = os.path.join(HERE, "..", "..", "reframework", "autorun", "coop8_story.lua")
s = io.open(p, encoding="utf-8").read()


def rep(old, new):
    global s
    assert old in s, old[:70]
    s = s.replace(old, new, 1)


rep('''local REPLAY_FRIEND_SCENES = false''',
'''-- Friend's scenes are replayed again (2026-11-27, owner: "the world completely shared in one game"), with the guards
-- the first version lacked (it replayed c21e000_01 into a game already past it, and that scene never ended):
--   * never a scene this game has played already (any origin; `played_here`, filled by the requestPlayEventImpl hook);
--   * only while the friend is within REPLAY_NEAR m (both in the same area, as when playing together);
--   * only within 10 s of the friend starting it, and only once its scene object is loaded here;
--   * a replayed scene still running after REPLAY_WATCHDOG s is skipped (and the friend's skip ends it anyway).
local REPLAY_FRIEND_SCENES = true
local REPLAY_NEAR, REPLAY_WATCHDOG = 40, 120
coop8_scenes_played_here = coop8_scenes_played_here or {}
local played_here = coop8_scenes_played_here''')

# record every scene this game plays
rep('''    local name = safe(function() return sdk.to_managed_object(args[3]):call("ToString") end)
    if not is_story_scene(name) then return end
    local now = os.clock()''',
'''    local name = safe(function() return sdk.to_managed_object(args[3]):call("ToString") end)
    if not is_story_scene(name) then return end
    played_here[name] = os.clock()
    local now = os.clock()''')

# guards when the friend's scene arrives
rep('''    log("friend started " .. name)''',
'''    if played_here[name] then log("friend started " .. name .. " (played here already, not again)") return end
    local fs_ = coop8_friend_pos and coop8_friend_pos(os.clock())
    local me = safe(function()
        local pm = sdk.get_managed_singleton("app.PropsManager")
        return pm:get_field("<Player>k__BackingField"):call("get_Transform"):call("get_Position")
    end)
    if not (fs_ and me) or (fs_.px - me.x) ^ 2 + (fs_.pz - me.z) ^ 2 > REPLAY_NEAR * REPLAY_NEAR then
        log("friend started " .. name .. " (too far away to share it, not replayed)") return
    end
    log("friend started " .. name)''')

# freshness 10 s instead of 60
rep('''        if now - p.t > 60 then log(p.name .. ": not loaded here after 60 s, dropped") table.remove(pending, 1) end''',
'''        if now - p.t > 10 then log(p.name .. ": not loaded here within 10 s, dropped") table.remove(pending, 1) end''')
rep('''    if p.ready and now < p.ready then return end''',
'''    if p.ready and now < p.ready then return end
    if played_here[p.name] and played_here[p.name] > p.t - 2 then
        log(p.name .. ": this game played it itself meanwhile, not replayed") table.remove(pending, 1) return
    end''')

# watchdog
rep('''    log(p.name .. ": played here for the friend, ok=" .. tostring(ok) .. (ok and "" or (" " .. tostring(err))))''',
'''    log(p.name .. ": played here for the friend, ok=" .. tostring(ok) .. (ok and "" or (" " .. tostring(err))))
    if ok then coop8_replay_watch = { name = p.name, t = now } end''')
rep('''log("loaded (generation " .. GEN .. ")")''',
'''-- watchdog for replayed scenes
re.on_frame(function()
    if coop8_story_gen ~= GEN then return end
    local w = coop8_replay_watch
    if not w then return end
    local now = os.clock()
    if not coop8_event_running(now) and now - w.t > 5 then coop8_replay_watch = nil return end
    if now - w.t > REPLAY_WATCHDOG then
        coop8_replay_watch = nil
        local ok = coop8_skip_scene and coop8_skip_scene("a replayed scene ran " .. REPLAY_WATCHDOG .. " s")
        log(w.name .. ": replayed scene still running after " .. REPLAY_WATCHDOG .. " s, skip asked: " .. tostring(ok))
    end
end)
log("loaded (generation " .. GEN .. ")")''')
io.open(p, "w", encoding="utf-8", newline="\n").write(s)
print("patched")
