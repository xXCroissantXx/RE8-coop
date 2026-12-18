-- t_jack_miss.lua (dev test, audit 2026-12-18, A2): while our player is jacked by something that isn't a jack we send
-- (a cutscene actor's), the search for our jack found nothing and ran again on every call (every frame and 10 times a
-- second: a scene-wide search each time). A miss is now remembered for 0.25 s (a find for 1 s, as before).
local jc = coop8_weapons_jack_cache
if not (jc and jack_key_for) then return "FAIL coop8_weapons_jack_cache missing" end
local fake = { get_address = function() return -12345 end }      -- no jack has this target
local was = { key = jc.key, j = jc.j, t = jc.t }
jc.key, jc.j, jc.t = nil, nil, -100
local bad = {}
jack_key_for(fake)
if jc.t < os.clock() - 0.05 then bad[#bad + 1] = "first call didn't search" end
jc.t = os.clock() - 0.1
local t1 = jc.t
jack_key_for(fake)
if jc.t ~= t1 then bad[#bad + 1] = "searched again 0.1 s after a miss" end
jc.t = os.clock() - 0.3
local t2 = jc.t
jack_key_for(fake)
if jc.t == t2 then bad[#bad + 1] = "didn't search 0.3 s after a miss" end
jc.key, jc.j, jc.t = was.key, was.j, was.t
return #bad == 0 and "PASS miss kept 0.25 s" or ("FAIL " .. table.concat(bad, "; "))
