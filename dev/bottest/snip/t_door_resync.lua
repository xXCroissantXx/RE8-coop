-- t_door_resync.lua (dev test, audit 2026-12-18, C13): the door re-sync list reads only doors found in the scene this
-- frame: a door object left in the list from an unloaded area (freed with it) is dropped, never called.
local W, f = coop8_world, coop8_world_resync
if not (W and W.doors) then return "SKIP coop8_world not here" end
if not f then return "FAIL coop8_world_resync missing" end
local called = false
local stale = { call = function() called = true return nil end, get_address = function() called = true return 1 end }
local id = "test_stale_door@0.0,-999.0,0.0"
W.doors[id] = { id = id, c = stale, a = 1, last = {}, sent_t = 0 }
local ok, out = pcall(f)
local left = W.doors[id] ~= nil
W.doors[id] = nil
if not ok then return "FAIL the re-sync errored: " .. tostring(out) end
if called then return "FAIL the stale door was called" end
if left then return "FAIL the stale door was left in the list" end
for _, l in ipairs(out or {}) do if l:find(id, 1, true) then return "FAIL the stale door was sent" end end
return "PASS stale door dropped, not called (" .. #(out or {}) .. " lines)"
