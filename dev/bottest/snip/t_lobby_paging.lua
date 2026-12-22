-- t_lobby_paging.lua (bot test, 2026-12-22): more friends or invites than a page holds are all reachable ("More..."), the
-- page never gets longer than its menu shows, and Back is always its last line. A member whose Steam name isn't known yet
-- isn't called "-".
local P = coop8_lobby_pages
local bad, n = {}, 0
local function want(what, got, w)
    n = n + 1
    if got ~= w then bad[#bad + 1] = what .. ": " .. tostring(got) .. " (want " .. tostring(w) .. ")" end
end
local function through(page, max, total, what)      -- every line seen while pressing More... round once
    if page.on_show then page.on_show() end
    local seen, count, longest, back_last = {}, 0, 0, true
    for turn = 1, total + 2 do
        local lines, more = page.build(), nil
        longest = math.max(longest, #lines)
        if lines[#lines].label ~= "Back" then back_last = false end
        for _, l in ipairs(lines) do
            if l.label == "More..." then more = l
            elseif l.label ~= "Back" and l.label ~= "Search again" and not seen[l.label] then seen[l.label] = true count = count + 1 end
        end
        if not more then break end
        more.run()
    end
    want(what .. ": all reachable", count, total)
    want(what .. ": fits", longest <= max, true)
    want(what .. ": Back is last", back_last, true)
end
local sf, si, ss = coop8_friends_fake, coop8_invites_fake, coop8_session_fake
local ok, err = pcall(function()
    local ver = coop8_lobby_net_version and coop8_lobby_net_version() or "?"
    coop8_session_fake = { state = "hosting", type = "invite", lobby = "1", owner = "1", owner_name = "Me", peer = "-", members = 1, error = "-", members_list = {} }
    for _, total in ipairs({ 1, 5, 6, 7, 11, 23 }) do
        coop8_friends_fake, coop8_invites_fake = {}, {}
        for i = 1, total do
            coop8_friends_fake[i] = { id = tostring(100 + i), flags = "C", ver = ver, name = "Friend " .. i }
            coop8_invites_fake[i] = { lobby = tostring(i), id = tostring(100 + i), mode = "tps", chapter = "Chapter 1", name = "Friend " .. i }
        end
        for _, m in ipairs({ { "main", 7 }, { "pmenu", 6 } }) do
            through(P.join_friend(m[1], m[2]), m[2], total, "join " .. m[1] .. " " .. total)
            through(P.invite_friend(m[1], m[2]), m[2], total, "invite " .. m[1] .. " " .. total)
            through(P.invites(m[1], m[2]), m[2], total, "invites " .. m[1] .. " " .. total)
        end
    end
    -- a party of 3-4: whoever is in it already isn't offered
    coop8_friends_fake = {}
    for i = 1, 4 do coop8_friends_fake[i] = { id = tostring(100 + i), flags = "C", ver = ver, name = "Friend " .. i } end
    coop8_session_fake = { state = "hosting", type = "invite", lobby = "1", owner = "1", owner_name = "Me", peer = "101", members = 3, error = "-",
        members_list = { { id = "1", me = true }, { id = "101" }, { id = "103" } } }
    local names = {}
    for _, l in ipairs(P.invite_friend("main", 7).build()) do names[#names + 1] = l.label end
    want("invite: not the members", table.concat(names, ","), "Friend 2,Friend 4,Back")
    local T = "\t"
    local r = coop8_lobby_members_parse({ member1 = "222" .. T .. "-" .. T .. "0" .. T .. "-" .. T .. "-" .. T .. "0" .. T .. "-", self = "111" })
    want("an unknown name reads as none", r[1] and r[1].name, nil)
    coop8_session_fake = { state = "hosting", members = 2, members_list = r }
    want("who is waited for", coop8_lobby_not_ready()[1], "your friend")
end)
coop8_friends_fake, coop8_invites_fake, coop8_session_fake = sf, si, ss
if not ok then return "FAIL " .. tostring(err) end
return #bad == 0 and ("PASS " .. n .. " checks") or ("FAIL " .. #bad .. " of " .. n .. ": " .. table.concat(bad, "; "))
