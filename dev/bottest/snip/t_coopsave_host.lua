-- t_coopsave_host.lua (bot test, 2026-12-22): whose a co-op save is: the host's Steam id, never their name. A guest who followed the
-- host's New Game had it noted under the name (v0.5.19): not found again when they joined, a Restart went to their own old save, and
-- a name with a space didn't read back at all, so the slot passed for the player's own. Those saves are given their id once the
-- host is seen. Pure, and the start itself with the game's calls stood in for.
local bad, n = {}, 0
local function eq(what, got, want) n = n + 1 if got ~= want then bad[#bad + 1] = what .. ": " .. tostring(got) .. " (want " .. tostring(want) .. ")" end end
local list = { [3] = { host = "Bot B", stamp = 7, chapter = "Chapter2_1", step = 1 }, [4] = { host = "765", stamp = 8, chapter = "Chapter1", step = 0 } }
local back = coop8_coopsave_parse(coop8_coopsave_write_list(list))
eq("a name with a space reads back", back[3] and back[3].host, "Bot B")
eq("an id reads back", back[4] and back[4].host, "765")
eq("a line without a host", coop8_coopsave_parse("coopsaves 1\nslot 3 stamp 1 step 1 chapter Chapter1 host \n")[3], nil)
if type(coop8_coopsave_adopt) ~= "function" then bad[#bad + 1] = "coop8_coopsave_adopt missing" else
    eq("the host is seen: their id", coop8_coopsave_adopt(back, "111", "Bot B"), 1)
    eq("  that slot", back[3].host, "111")
    eq("  not another's", back[4].host, "765")
    eq("  once", coop8_coopsave_adopt(back, "111", "Bot B"), 0)
    eq("a friend called 765 isn't that id", coop8_coopsave_adopt(back, "222", "765"), 0)
    eq("no name", coop8_coopsave_adopt(back, "222", "-"), 0)
    -- a name Steam doesn't have yet comes empty: asked again when it is there (review 2026-12-22)
    local C, was = coop8_coopsave, coop8_coopsave.adopted
    C.adopted = nil coop8_coopsave_adopt_now("333", "")
    eq("an empty name isn't the last word", C.adopted, nil)
    C.adopted = was
    eq("no id", coop8_coopsave_adopt({ [1] = { host = "X" } }, "-", "X"), 0)
end
-- the start: what it writes down as the host
local fake = coop8_session_fake
if type(coop8_lobby_guest_host) == "function" then
    coop8_session_fake = { state = "joined", owner = "111", owner_name = "Bot B", peer = "111", lobby = "1", members = 2 }
    eq("a followed New Game is the id's", coop8_lobby_guest_host("Bot B"), "111")
    coop8_session_fake = fake
else bad[#bad + 1] = "coop8_lobby_guest_host missing" end
-- (review 2026-12-22) an older co-op save with this host, then their New Game followed: a Restart in it brings the host's world, and
-- the older save must not become this game's (its checkpoints and things would go over it)
do
    local C, W = coop8_coopsave, coop8_hostworld
    local keep, kb, kh, stamps = {}, W.borrowed, W.text_host, coop8_coopsave_stamps
    for _, k in ipairs({ "list", "coop", "host", "slot", "alone", "from", "said_behind", "tell", "fresh" }) do keep[k] = C[k] end
    local now, state = fs.read("coop8_coopsave_now.txt"), fs.read("coop8_hostworld_state.txt")
    local ok, e = pcall(function()
        C.list = { [7] = { host = "111", stamp = 5, chapter = "Chapter2_3", step = 400 } }
        coop8_coopsave_stamps = function() return { [7] = 5 } end
        coop8_coopsave_enter("111", nil, false, true)
        eq("the new game: no co-op save", C.slot, nil)
        W.text_host = "111"
        if not coop8_hostworld_borrowed_now then error("coop8_hostworld_borrowed_now missing", 0) end
        coop8_hostworld_borrowed_now("loaded")
        eq("a Restart in it: still none", C.slot, nil)
        coop8_coopsave_leave("test")
        coop8_hostworld_borrowed_now("loaded")
        eq("joined another day: that save", C.slot, 7)
    end)
    if not ok then bad[#bad + 1] = tostring(e) end
    coop8_coopsave_stamps = stamps
    for _, k in ipairs({ "list", "coop", "host", "slot", "alone", "from", "said_behind", "tell", "fresh" }) do C[k] = keep[k] end
    W.borrowed, W.text_host = kb, kh
    if now then fs.write("coop8_coopsave_now.txt", now) end
    if state then fs.write("coop8_hostworld_state.txt", state) end
end
return (#bad == 0 and "PASS " or "FAIL ") .. (n - #bad) .. "/" .. n .. (#bad > 0 and " | " .. table.concat(bad, " | ") or "")
