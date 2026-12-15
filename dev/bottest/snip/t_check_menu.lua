-- t_check_menu.lua (dev test, one bot in play, linked): the "World check" setting (F9). Its row cycles
-- Fix -> Report only -> Off -> Fix and saves to coop8_menu.json; in Report only a record that should be fixed is
-- logged "-> report" and no fix is asked ("wfix"); Off sends no "wsum". A made-up record (key ffff...) stands in for
-- a difference; it is removed after, and the setting put back.
local item = coop8_menu_world_check_item
if not (item and coop8_check_mode and coop8_check_decide and coop8_check_on_census) then return "FAIL: no World check row / mode / decide" end
if coop8_friend_pos and not coop8_friend_pos(os.clock()) then return "SKIP: not linked (the check only runs with the friend)" end
local CK = coop8_check
local KEY = "ffffffff0000000000000000ffffffff"
local bad = {}
local was = coop8_check_mode()
local function press() item.run() return coop8_check_mode() end
local function saved() return (fs.read("coop8_menu.json") or ""):match('"world_check"%s*:%s*"(%a+)"') end
-- 1. the row cycles and saves
local n = 0
while coop8_check_mode() ~= "fix" and n < 3 do press() n = n + 1 end
local seq = { press(), press(), press() }
if table.concat(seq, ",") ~= "report,off,fix" then bad[#bad + 1] = "cycle from fix = " .. table.concat(seq, ",") end
press()
if saved() ~= "report" then bad[#bad + 1] = "saved " .. tostring(saved()) .. " (want report)" end
local _, value = item.label()
if value ~= "Report only" then bad[#bad + 1] = "row shows " .. tostring(value) end
-- 2. Report only: a difference the friend's value should win is reported, no wfix
local now = os.clock()
CK.diff[KEY] = { kind = "app.SaveDataSection_PropsConfigure", seen_t = now - 100, stored = true, fields = { Broken = { "0", "1" } } }
local function queued(prefix)
    for _, t in ipairs(CK.outq or {}) do if t:sub(1, #prefix) == prefix then return true end end
    return false
end
CK.outq = {}
coop8_check_on_census(os.clock(), CK.census)
if coop8_check_fix_pass then coop8_check_fix_pass(os.clock()) end
if coop8_check_decide(KEY, "Broken") ~= "report" then bad[#bad + 1] = "report only: decide = " .. tostring(coop8_check_decide(KEY, "Broken")) end
if queued("wfix " .. KEY) then bad[#bad + 1] = "report only: a wfix was asked" end
-- (the same in Fix: a wfix is asked, so the test can fail)
while coop8_check_mode() ~= "fix" do press() end
CK.diff[KEY].wfix_t, CK.diff[KEY].wait = nil, nil
CK.outq = {}
coop8_check_on_census(os.clock(), CK.census)
if coop8_check_fix_pass then coop8_check_fix_pass(os.clock()) end
local fix_asked = queued("wfix " .. KEY)
local fix_wait = CK.diff[KEY] and CK.diff[KEY].wait
if not fix_asked and not fix_wait then bad[#bad + 1] = "fix: no wfix and no wait" end
-- 3. Off: no wsum
while coop8_check_mode() ~= "off" do press() end
CK.outq = {}
coop8_check_on_census(os.clock(), CK.census)
if coop8_check_fix_pass then coop8_check_fix_pass(os.clock()) end
if queued("wsum") then bad[#bad + 1] = "off: a wsum was sent" end
CK.diff[KEY] = nil
while coop8_check_mode() ~= was do press() end
return #bad == 0 and ("TCM PASS cycle, saved, report only, off (fix " .. (fix_asked and "asked" or ("waits " .. tostring(fix_wait))) .. ")")
    or ("TCM FAIL " .. table.concat(bad, "; "))
