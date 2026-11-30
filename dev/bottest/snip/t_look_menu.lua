-- t_look_menu.lua (dev test): the "Your character" line of the co-op menus. It is in the F9 menu's list and on the pause
-- menu's Settings page, with our character as its value; it opens one page (Ethan, Chris, Rose, Heisenberg, Back),
-- "Chris" opens his outfits (Coat, Tactical gear, Night vision, Back), every page fits the pause menu's 6 rows, and
-- picking a character makes it ours (put back after).
-- Pages are opened through the open function given to coop8_look_pages (captured here, nothing is shown).
local function lab(l) local v = type(l.label) == "function" and { l.label() } or { l.label, l.value } return tostring(v[1]), v[2] end
if not (coop8_look_pages and coop8_menu_items_now and coop8_menu_pause_page and coop8_set_look) then return "FAIL: no menu look functions" end
local bad, notes = {}, {}
local before = coop8_my_look or "ethan"
-- F9 list
local f9 = false
for _, it in ipairs(coop8_menu_items_now()) do if it.label == "Your character" then f9 = it.value end end
if f9 ~= coop8_look_by_key(before).name then bad[#bad + 1] = "F9 line: " .. tostring(f9) end
-- pause menu: Settings page
local captured, real = nil, coop8_pausemenu_open
coop8_pausemenu_open = function(p) captured = p return true end
local settings_has = false
pcall(function()
    for _, l in ipairs(coop8_menu_pause_page().build()) do
        if lab(l) == "Settings" then l.run() end
    end
    for _, l in ipairs(captured and captured.build() or {}) do
        if lab(l) == "Your character" then settings_has = true end
    end
end)
coop8_pausemenu_open = real
if not settings_has then bad[#bad + 1] = "no Your character on the pause Settings page" end
-- the pages
local stack = {}
local top = coop8_look_pages(function(p) stack[#stack + 1] = p end, function() table.remove(stack) end)
local names = {}
for _, l in ipairs(top.build()) do names[#names + 1] = (lab(l)) end
if table.concat(names, ",") ~= "Ethan,Chris,Rose,Heisenberg,Back" then bad[#bad + 1] = "top page: " .. table.concat(names, ",") end
notes[#notes + 1] = "top: " .. table.concat(names, ", ")
for _, l in ipairs(top.build()) do if lab(l) == "Chris" then l.run() end end
local chris = stack[#stack]
local cn = {}
for _, l in ipairs(chris and chris.build() or {}) do cn[#cn + 1] = (lab(l)) end
if table.concat(cn, ",") ~= "Coat,Tactical gear,Night vision,Back" then bad[#bad + 1] = "Chris page: " .. table.concat(cn, ",") end
notes[#notes + 1] = "Chris: " .. table.concat(cn, ", ")
-- pick from Chris's page, then from the top page
local pick = before == "chris_gear" and "Night vision" or "Tactical gear"
local want = before == "chris_gear" and "chris_nv" or "chris_gear"
for _, l in ipairs(chris and chris.build() or {}) do if lab(l) == pick then l.run() end end
if coop8_my_look ~= want then bad[#bad + 1] = "picking " .. pick .. " gave " .. tostring(coop8_my_look) end
local _, v = lab(chris.build()[pick == "Night vision" and 3 or 2])
if v ~= "picked" then bad[#bad + 1] = pick .. " not marked picked" end
local _, tv = lab(top.build()[2])
if tv ~= coop8_look_by_key(want).short then bad[#bad + 1] = "top Chris line value " .. tostring(tv) end
for _, l in ipairs(top.build()) do if lab(l) == "Rose" then l.run() end end
if coop8_my_look ~= "rose" then bad[#bad + 1] = "picking Rose gave " .. tostring(coop8_my_look) end
coop8_set_look(before)
if coop8_my_look ~= before then bad[#bad + 1] = "couldn't put " .. before .. " back" end
return (#bad == 0 and "PASS " or "FAIL ") .. table.concat(notes, " | ") .. (#bad > 0 and (" | problems: " .. table.concat(bad, "; ")) or "")
