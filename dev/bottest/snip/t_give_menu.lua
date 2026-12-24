-- t_give_menu.lua (dev test): the menus' "Give an item" (coop8_menu.lua, v0.5, 2026-11-30), with the bag and the give
-- stood in for (coop8_items_giveable / coop8_items_give replaced while it runs; nothing is given).
--   F9: "Give an item" right under "Go to my friend".
--   Pause menu's Co-op page: Go to my friend, Give an item, Session, Settings, then Leave co-op while a friend is linked
--   (Join a friend otherwise), Back; its Settings page: Friend's body, Player collision, Friend marker, Enemy health, Co-op messages, Supplies, Your
--   character, Back. Every page fits the pause menu's 6 rows.
--   The give page with 9 items in 6 rows: 4 items, More... (1-4 of 9), Back; More... goes 5-8, 9-9, then 1-4 again.
--   How many: 12 -> One x1, Half x6, All x12; 3 -> One, All x3; 1 -> One. Picking Half asks for 6 and goes back a page.
--   No friend: "Your friend isn't connected"; nothing to give: "Nothing you can give"; each with Back.
local function lab(l) local v = type(l.label) == "function" and { l.label() } or { l.label, l.value } return tostring(v[1]), v[2] end
local function labels(lines) local t = {} for _, l in ipairs(lines) do t[#t + 1] = (lab(l)) end return table.concat(t, ",") end
if not (coop8_give_page and coop8_menu_pause_page and coop8_menu_items_now) then return "FAIL: no give page" end
local bad, notes = {}, {}
local real = { giveable = coop8_items_giveable, give = coop8_items_give, pos = coop8_friend_pos, open = coop8_pausemenu_open,
    fake = coop8_session_fake }
local ok, err = pcall(function()
    -- F9
    local f9 = {}
    -- (2026-12-18) a guest's own lines (v0.5.12+) come between, by design: left out of the order check
    local GUEST_ONLY = { ["Catch up to the host"] = true, ["Load the host's world"] = true }
    for _, it in ipairs(coop8_menu_items_now()) do if not GUEST_ONLY[it.label] then f9[#f9 + 1] = it.label end end
    local go, give = nil, nil
    for i, l in ipairs(f9) do if l == "Go to my friend" then go = i elseif l == "Give an item" then give = i end end
    if not (go and give == go + 1) then bad[#bad + 1] = "F9: " .. table.concat(f9, ",") end
    -- pause menu: linked, then not
    coop8_friend_pos = function() return { px = 0, py = 0, pz = 0 } end
    local want = "Go to my friend,Give an item,Session,Settings,Leave co-op,Back"
    if labels(coop8_menu_pause_page().build()) ~= want then bad[#bad + 1] = "Co-op page (linked): " .. labels(coop8_menu_pause_page().build()) end
    coop8_friend_pos = function() return nil end
    coop8_session_fake = { state = "none", type = "-", lobby = "-", owner = "-", owner_name = "-", peer = "-", members = 0, error = "-" }
    want = "Go to my friend,Give an item,Session,Settings,Join a friend,Back"
    if labels(coop8_menu_pause_page().build()) ~= want then bad[#bad + 1] = "Co-op page (alone): " .. labels(coop8_menu_pause_page().build()) end
    local captured = nil
    coop8_pausemenu_open = function(p) captured = p return true end
    for _, l in ipairs(coop8_menu_pause_page().build()) do if lab(l) == "Settings" then l.run() end end
    want = "Friend's body,Player collision,Friend marker,Enemy health,Co-op messages,Supplies,Your character,Back"
    if not captured or labels(captured.build()) ~= want then bad[#bad + 1] = "Settings page: " .. (captured and labels(captured.build()) or "none") end
    -- the give page in 6 rows, 9 items
    coop8_friend_pos = function() return { px = 0, py = 0, pz = 0 } end
    local items = {}
    for i = 1, 9 do items[i] = { id = 1000 + i, n = ({ 12, 3, 1, 5, 7, 2, 30, 4, 9 })[i], name = "Item " .. i } end
    coop8_items_giveable = function() return items end
    local asked = nil
    coop8_items_give = function(id, n) asked = { id, n } return true end
    local stack, refreshed = {}, 0
    local page = coop8_give_page(function(p) stack[#stack + 1] = p end, function() table.remove(stack) end, function() refreshed = refreshed + 1 end, 6)
    local function more_value(lines) for _, l in ipairs(lines) do local a, v = lab(l) if a == "More..." then return v end end end
    local seen = {}
    for k = 1, 4 do
        local lines = page.build()
        if #lines > 6 then bad[#bad + 1] = #lines .. " lines in 6 rows" end
        seen[#seen + 1] = tostring(more_value(lines))
        if k < 4 then for _, l in ipairs(lines) do if lab(l) == "More..." then l.run() end end end
    end
    if table.concat(seen, ",") ~= "1-4 of 9,5-8 of 9,9-9 of 9,1-4 of 9" then bad[#bad + 1] = "paging: " .. table.concat(seen, ",") end
    if refreshed ~= 3 then bad[#bad + 1] = "More... refreshed " .. refreshed .. " times" end
    notes[#notes + 1] = "pages " .. table.concat(seen, " / ")
    local first = page.build()
    if labels(first) ~= "Item 1,Item 2,Item 3,Item 4,More...,Back" then bad[#bad + 1] = "give page: " .. labels(first) end
    -- how many
    local function amounts(i)
        stack = {}
        page.build()[i].run()
        local top = stack[#stack]
        local t = {}
        for _, l in ipairs(top and top.build() or {}) do local a, v = lab(l) t[#t + 1] = a .. (v and (" " .. v) or "") end
        return table.concat(t, ","), top
    end
    local a12, top12 = amounts(1)
    local a3 = amounts(2)
    local a1 = amounts(3)
    if a12 ~= "One x1,Half x6,All x12,Back" then bad[#bad + 1] = "12: " .. a12 end
    if a3 ~= "One x1,All x3,Back" then bad[#bad + 1] = "3: " .. a3 end
    if a1 ~= "One x1,Back" then bad[#bad + 1] = "1: " .. a1 end
    notes[#notes + 1] = "12 -> " .. a12
    stack = { page, top12 }
    for _, l in ipairs(top12.build()) do if lab(l) == "Half" then l.run() end end
    if not (asked and asked[1] == 1001 and asked[2] == 6) then bad[#bad + 1] = "Half asked for " .. tostring(asked and asked[2]) end
    if #stack ~= 1 then bad[#bad + 1] = "after Half " .. #stack .. " page(s), want 1" end
    -- notes
    coop8_friend_pos = function() return nil end
    if labels(page.build()) ~= "Your friend isn't connected,Back" then bad[#bad + 1] = "alone: " .. labels(page.build()) end
    coop8_friend_pos = function() return { px = 0, py = 0, pz = 0 } end
    items = {}
    if labels(page.build()) ~= "Nothing you can give,Back" then bad[#bad + 1] = "empty: " .. labels(page.build()) end
end)
coop8_items_giveable, coop8_items_give, coop8_friend_pos, coop8_pausemenu_open, coop8_session_fake =
    real.giveable, real.give, real.pos, real.open, real.fake
if not ok then return "FAIL error: " .. tostring(err) end
return (#bad == 0 and "PASS " or "FAIL ") .. table.concat(notes, " | ") .. (#bad > 0 and (" | problems: " .. table.concat(bad, "; ")) or "")
