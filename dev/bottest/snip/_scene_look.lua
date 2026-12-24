-- what runs here and whether our player is part of it (dev probe)
local now = os.clock()
local t = coop8_story_flows() local s = {}
for k, v in pairs(t) do s[#s + 1] = k .. "=" .. v end table.sort(s)
local p = B.player() local o = p and p:call("get_Transform"):call("get_Position")
return string.format("%s | run=%s [%s] cut=%s ours=%s | %s | %s", table.concat(s, " "), tostring(coop8_event_running(now)),
    table.concat(coop8_running_scene_names() or {}, ","), tostring(coop8_cutscene_running(now)), tostring(coop8_scene_ours(now)),
    o and string.format("%.1f %.1f %.1f", o.x, o.y, o.z) or "no player", tostring(coop8_current_chapter and coop8_current_chapter()))
