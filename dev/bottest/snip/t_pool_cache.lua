-- t_pool_cache.lua (dev test, audit 2026-12-18, B11): which scene managers are enemy pools is kept by address; a
-- chapter load frees managers and the addresses come back as others. The list starts again every 30 s and at our
-- world's jumps.
local C = coop8_story_pool_cache
if not C then return "FAIL coop8_story_pool_cache missing" end
local c = C()
c.list[123456789] = true
c.set_t(os.clock() - 31)
coop8_event_running(os.clock() + 1)        -- (asks every manager)
local after = C()
if after.list[123456789] ~= nil then return "FAIL a 31 s old list was kept" end
after.list[123456789] = true
coop8_world_jump_listeners.story("retry")
if C().list[123456789] ~= nil then return "FAIL kept over our Restart" end
return "PASS flushed after 30 s and at our Restart"
