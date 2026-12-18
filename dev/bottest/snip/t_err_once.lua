-- t_err_once.lua (dev test, audit 2026-12-18, A13): an error that comes back every frame (the weapons' equip, pose
-- and gun polls, the carried object's send and move) was logged every frame. coop8_err_new says whether an error
-- is new for its place (a different text than the last one there).
local f = coop8_err_new
if not f then return "FAIL coop8_err_new missing" end
local k = "t_err_once " .. tostring(os.clock())
local bad = {}
if f(k, "boom") ~= true then bad[#bad + 1] = "first not new" end
if f(k, "boom") ~= false then bad[#bad + 1] = "same again was new" end
if f(k, "bang") ~= true then bad[#bad + 1] = "another text not new" end
if f(k .. "2", "bang") ~= true then bad[#bad + 1] = "another place not new" end
return #bad == 0 and "PASS 4 cases" or ("FAIL " .. table.concat(bad, "; "))
