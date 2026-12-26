-- t_code_join.lua (dev test, at the main menu): joining by code leaves both pages (Search sessions under it too), so the lobby can open
local bad, n, cmds = {}, 0, {}
local function want(what, got, w) n = n + 1 if got ~= w then bad[#bad + 1] = what .. ": " .. tostring(got) .. " not " .. tostring(w) end end
local cmd, fake = coop8_net_command, coop8_sessions_fake
local function row(id, name) return { lobby = id, kind = "code", host_id = "9", members = "1/4", mode = "tps", chapter = "Chapter 1", host_name = name } end
local ok, err = pcall(function()
    coop8_net_command = function(c) cmds[#cmds + 1] = c return true end
    for _, two in ipairs({ false, true }) do
        cmds = {}
        want("at the game's own menu", coop8_gamemenu_state("main"), "game")
        coop8_gamemenu_open("main", coop8_lobby_pages.find("main", 7))
        local page = coop8_lobby_pages.code("main")
        coop8_gamemenu_open("main", page)
        for _, d in ipairs({ 1, 2, 3, 4 }) do coop8_lobby_code_digit(d) end
        page.build()[1].run()
        coop8_sessions_fake = { state = "done", raw = 1, list = two and { row("5", "Alex"), row("6", "Sam") } or { row("5", "Alex") } }
        coop8_lobby_code_step()
        if two then page.build()[1].run() end
        local after
        for i, c in ipairs(cmds) do if c:find("^session join 5") then after = #cmds - i end end
        want((two and "picked" or "found") .. ": joined, and no search after it", after, 0)
        want("both pages left", coop8_gamemenu_state("main"), "game")
        want("a failure is about joining", coop8_lobby_last(), "join")
        while coop8_gamemenu_state("main") == "page" do coop8_gamemenu_back("main") end
    end
end)
coop8_net_command, coop8_sessions_fake = cmd, fake
if not ok then bad[#bad + 1] = "error: " .. tostring(err) end
return (#bad == 0 and "PASS " or "FAIL ") .. (n - #bad) .. "/" .. n .. (bad[1] and ": " .. table.concat(bad, "; ") or "")
