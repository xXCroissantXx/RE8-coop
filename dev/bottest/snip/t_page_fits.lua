-- t_page_fits.lua (dev test, 2026-12-26): the game's lists draw only so many rows (the pause menu 6, the main menu 7) and leave out the
-- rest without a word: with ten lines on Settings its last four were gone, "Your character" and "Back" among them (two in v0.6.5).
-- Opens every page of both menus' Co-op entry, alone, searching, with many sessions, hosting and joined, and checks that each page fits
-- and ends on Back (or Cancel), and that every setting can be reached from the pause menu. Pages are only built (the menus' open functions
-- are caught) and nothing goes to Steam.
if not (coop8_menu_pause_page and coop8_lobby_root_page and coop8_pausemenu_lines_max and coop8_gamemenu_lines_max) then return "FAIL: no menus" end
local OPENS = {}
for _, n in ipairs({ "Session", "Settings", "Game rules", "On screen", "Your character", "Chris", "Host a session", "Search sessions", "Join with a code",
    "Quick join", "Invites", "Join a friend", "Invite a friend", "Give an item", "What to play", "Stage" }) do OPENS[n] = true end
local real = { pm = coop8_pausemenu_open, gm = coop8_gamemenu_open, net = coop8_net_command, s = coop8_session_fake, f = coop8_sessions_fake,
    i = coop8_invites_fake, items = coop8_items_giveable, pos = coop8_friend_pos }
local bad, pages, seen = {}, 0, {}
local caught
local function catch(a, b) caught = type(a) == "table" and a or b return true end
local function lab(l) if type(l.label) == "function" then return tostring((l.label())) end return tostring(l.label) end
local function walk(page, max, path, depth)
    if page.on_show then page.on_show() end
    local lines, names = page.build and page.build() or page.lines or {}, {}
    for _, l in ipairs(lines) do names[#names + 1] = lab(l) seen[path:match("^%a+") .. ":" .. lab(l)] = true end
    pages = pages + 1
    local last = names[#names]
    if #lines > max then bad[#bad + 1] = path .. ": " .. #lines .. " lines in " .. max .. " rows: " .. table.concat(names, ",") end
    if last ~= "Back" and last ~= "Cancel" then bad[#bad + 1] = path .. " ends on " .. tostring(last) end
    if depth >= 5 then return end
    for i, l in ipairs(lines) do
        if OPENS[names[i]] then
            caught = nil
            l.run()
            if caught then walk(caught, max, path .. " > " .. names[i], depth + 1) end
        end
    end
end
local function sess(i, kind) return { lobby = tostring(109775241000000100 + i), kind = kind, host_id = tostring(i), members = "1/4", mode = "fps",
    chapter = "Chapter " .. i, host_name = "Host" .. i } end
local many = {}
for i = 1, 8 do many[i] = sess(i, i <= 5 and "friend" or "public") end
local function S(state, t)
    local s = { state = state, type = "-", lobby = "-", owner = "-", owner_name = "-", peer = "-", members = 0, error = "-" }
    for k, v in pairs(t or {}) do s[k] = v end
    return s
end
local CASES = {
    { "alone", S("none"), { state = "done", raw = 8, list = many } },
    { "searching", S("none"), { state = "searching", raw = 0, list = many } },
    { "failed", S("failed", { error = "Steam said no" }), { state = "failed", raw = 0, list = {} } },
    { "hosting", S("hosting", { type = "code", code = "4821", lobby = "1", owner = "2", owner_name = "Me", members = 1, max = 4 }), { state = "done", raw = 0, list = {} } },
    { "joined", S("joined", { type = "public", lobby = "1", owner = "2", owner_name = "Pal", members = 2, max = 4 }), { state = "done", raw = 0, list = {} } },
}
local ok, err = pcall(function()
    coop8_pausemenu_open, coop8_gamemenu_open = catch, catch
    coop8_net_command = function() return true end
    local items = {}
    for i = 1, 9 do items[i] = { id = 1000 + i, n = 3, name = "Item " .. i } end
    coop8_items_giveable = function() return items end
    coop8_friend_pos = function() return { px = 0, py = 0, pz = 0 } end
    coop8_invites_fake = {}
    for i = 1, 8 do coop8_invites_fake[i] = { id = tostring(i), name = "Pal" .. i, lobby = tostring(i), chapter = "Chapter " .. i } end
    for _, c in ipairs(CASES) do
        coop8_session_fake, coop8_sessions_fake = c[2], c[3]
        walk(coop8_menu_pause_page(), coop8_pausemenu_lines_max(), "Pause (" .. c[1] .. ")", 1)
        walk(coop8_lobby_root_page(), coop8_gamemenu_lines_max("main"), "Main (" .. c[1] .. ")", 1)
    end
    for _, n in ipairs({ "Enemy strength", "Skip cutscenes", "Friend's body", "Player collision", "Friend marker", "Enemy health", "Co-op messages",
        "Supplies", "Your character" }) do
        if not seen["Pause:" .. n] then bad[#bad + 1] = n .. " can't be reached from the pause menu" end
    end
    if pages < 40 then bad[#bad + 1] = "only " .. pages .. " pages opened" end
end)
coop8_pausemenu_open, coop8_gamemenu_open, coop8_net_command = real.pm, real.gm, real.net
coop8_session_fake, coop8_sessions_fake, coop8_invites_fake = real.s, real.f, real.i
coop8_items_giveable, coop8_friend_pos = real.items, real.pos
if coop8_lobby_data then coop8_lobby_data.quick = nil end
if not ok then bad[#bad + 1] = "error: " .. tostring(err) end
return (#bad == 0 and "PASS " or "FAIL ") .. pages .. " pages" .. (#bad > 0 and (" | " .. table.concat(bad, "; ")) or "")
