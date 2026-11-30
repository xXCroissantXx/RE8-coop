-- t_look_menu.lua (dev test): the "Your character" line of the co-op menus. It is in the F9 menu's list and on the pause
-- menu's Settings page, with our character as its value; it opens a page of the groups, a group opens its characters,
-- every page fits the pause menu's 6 rows ("More..." goes on to the rest), and picking a character makes it ours.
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
local function lines(p) return p.build() end
local groups = lines(top)
if #groups > 6 then bad[#bad + 1] = "groups page has " .. #groups .. " lines" end
local names = {}
for _, l in ipairs(groups) do names[#names + 1] = lab(l) end
notes[#notes + 1] = "groups: " .. table.concat(names, ", ")
-- open Villains, page through it, pick Heisenberg
local pick = before == "heisenberg" and "moreau" or "heisenberg"
local want_name = coop8_look_by_key(pick).name
local picked, pages, most = false, 0, 0
for _, l in ipairs(groups) do if lab(l) == "Villains" then l.run() end end
local seen = {}
while #stack > 0 and pages < 10 and not picked do
    local page = stack[#stack]
    pages = pages + 1
    local ls = lines(page)
    most = math.max(most, #ls)
    local more = nil
    for _, l in ipairs(ls) do
        local n = lab(l)
        seen[#seen + 1] = n
        if n == want_name then l.run() picked = true break end
        if n == "More..." then more = l end
    end
    if not picked then if more then more.run() else break end end
end
if not picked then bad[#bad + 1] = "never found " .. want_name .. " (" .. table.concat(seen, ", ") .. ")" end
if most > 6 then bad[#bad + 1] = "a Villains page has " .. most .. " lines" end
if coop8_my_look ~= pick then bad[#bad + 1] = "ours after picking: " .. tostring(coop8_my_look) end
notes[#notes + 1] = string.format("Villains: %d page(s), %d lines at most", pages, most)
coop8_set_look(before)
return (#bad == 0 and "PASS" or "FAIL") .. " " .. table.concat(notes, "; ") .. (#bad > 0 and ("; problems: " .. table.concat(bad, "; ")) or "")
