-- t_f9_session.lua (bot test, plan Task 3 as ruled: in play the co-op page stays on F9): the F9 menu has a "Session"
-- line; it opens a page with the session's lines (coop8_lobby_session_lines("pause"): no Start lines in play) and
-- Back; Back returns to the F9 list. Uses coop8_session_fake. Any copy. Prints "TF9 PASS" / "TF9 FAIL: ...".
if type(coop8_menu_items_now) ~= "function" then return "TF9 FAIL: coop8_menu_items_now missing" end
local M = coop8_menu_state
local keep_open, keep_sel = M.open, M.sel
local bad = {}
coop8_session_fake = { state = "none", type = "-", lobby = "-", owner = "-", owner_name = "-", peer = "-", members = 0, error = "-" }
local ok, err = pcall(function()
    M.open, M.stack, M.page, M.sel = true, nil, nil, 1
    local items = coop8_menu_items_now()
    local idx
    for i, it in ipairs(items) do if it.label == "Session" then idx = i end end
    if not idx then bad[#bad + 1] = "no Session line: " .. table.concat((function() local t = {} for _, x in ipairs(items) do t[#t + 1] = x.label end return t end)(), ", ") return end
    items[idx].run(os.clock())
    local page = coop8_menu_items_now()
    local labels = {}
    for _, x in ipairs(page) do labels[#labels + 1] = x.label end
    local s = table.concat(labels, ", ")
    if not (s:find("Host a session", 1, true) and s:find("Search sessions", 1, true) and s:find("Quick join", 1, true) and labels[#labels] == "Back") then bad[#bad + 1] = "page: " .. s end
    if s:find("Start:", 1, true) then bad[#bad + 1] = "Start lines in play: " .. s end
    page[#page].run(os.clock())
    if M.stack and #M.stack > 0 then bad[#bad + 1] = "Back left " .. #M.stack .. " page(s)" end
end)
M.open, M.sel, M.stack = keep_open, keep_sel or 1, nil
coop8_session_fake = nil
if not ok then return "TF9 FAIL: error " .. tostring(err) end
return #bad == 0 and "TF9 PASS" or ("TF9 FAIL: " .. table.concat(bad, "; "))
