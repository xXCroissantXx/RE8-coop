-- t_door_confirm.lua (dev test, one frame): between two scans for doors (0.5 s) the doors we know are only asked whether they are
-- still there; one that went (its area unloaded) is dropped, and nothing else is asked of it. 2026-12-23: the scan ran at each look.
local W = coop8_world
if not (W and W.confirm) then return "FAIL t_door_confirm: no coop8_world.confirm" end
local asked = {}
local function door(id, there)
    local c = {}
    function c:call(m) asked[#asked + 1] = id .. "." .. m if m == "get_Valid" then return there end error("asked " .. m) end
    function c:get_address() return 1 end
    return { id = id, c = c, a = 1, last = {}, sent_t = 0 }
end
local now = os.clock()                      -- one time for both: a scan that falls due in between is no fault (failed once, 2026-12-24)
if not W.confirm(now) then return "SKIP t_door_confirm: the scene can't be read now" end
local real, n0 = W.doors, W.scans
W.doors = { here = door("here", true), gone = door("gone", false) }
local ok, r = pcall(W.confirm, now)
local here, gone = W.doors.here ~= nil, W.doors.gone ~= nil
W.doors = real
local bad = {}
if not ok or r ~= true then bad[#bad + 1] = "said " .. tostring(r) end
if not here then bad[#bad + 1] = "the door that is there was dropped" end
if gone then bad[#bad + 1] = "the one that went was kept" end
if W.scans ~= n0 then bad[#bad + 1] = "scanned the scene" end
for _, a in ipairs(asked) do if not a:find("get_Valid", 1, true) then bad[#bad + 1] = a end end
if #bad > 0 then return "FAIL t_door_confirm: " .. table.concat(bad, "; ") end
return "PASS t_door_confirm: the door that went is dropped, the other kept, no scan"
