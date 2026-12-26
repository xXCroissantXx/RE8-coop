-- t_place_rules.lua (bot test, any place): the lobby's picture. The host's game says where it plays, or played last ("017 Chapter2_6": the
-- game's own loading picture and the chapter), and everyone in the lobby sees it.
local bad, n = {}, 0
local function want(what, got, w) n = n + 1 if got ~= w then bad[#bad + 1] = what .. ": " .. tostring(got) .. " (want " .. tostring(w) .. ")" end end
if not coop8_lobby_place_word then return "FAIL no place" end
want("word", coop8_lobby_place_word("Loading017", "Chapter2_6"), "017 Chapter2_6")
want("rose", coop8_lobby_place_word("Ch10Loading005", "Chapter10_2_3"), "r005 Chapter10_2_3")
want("none known", coop8_lobby_place_word("Loading000", "Chapter2_6"), nil) want("no chapter", coop8_lobby_place_word("Loading017", nil), nil) want("no name", coop8_lobby_place_word(nil, "Chapter2_6"), nil)
want("fits Steam's 24", #coop8_lobby_place_word("Ch10Loading005", "Chapter10_2_3") <= 24, true)
local function take(t) local a, b = coop8_lobby_place_take(t) return tostring(a) .. "|" .. tostring(b) end
want("take", take("017 Chapter2_6"), "017|Chapter2_6") want("take rose", take("r005 Chapter10_2_3"), "r005|Chapter10_2_3")
for _, junk in ipairs({ "-", "", "17 Chapter2_6", "999 Chapter2_6", "000 Chapter2_6", "r099 Chapter10_1", "017 ../x", "017", "017 Chapter2_6 x" }) do want("junk '" .. junk .. "'", take(junk), "nil|nil") end
want("path", coop8_lobbyui_pic_path("017"), "GUI/ui0220/tex/ui0220_017_IM.tex") want("no path", coop8_lobbyui_pic_path("../x"), nil)
want("rose's path", coop8_lobbyui_pic_path("r005"), "_GE/GUI/ui18220/tex/ui18220_005_IM.tex")
local owned = coop8_rose_owned
coop8_rose_owned = function() return false end
want("rose's picture without the DLC", coop8_lobbyui_picture("r005"), nil) want("the story's without it", coop8_lobbyui_picture("017") ~= nil, true)
coop8_rose_owned = owned
-- the lobby
local sf, own = coop8_session_fake, coop8_lobby_place_own
local ok, err = pcall(function()
    local function lobby(state, place, chapter, game) coop8_session_fake = { state = state, type = "public", lobby = "5", owner = "9", owner_name = "Alex", peer = "-", members = 2, max = 4,
        error = "-", chapter = chapter or "-", game = game or "story", place = place, members_list = {} } return coop8_lobby_info().pic end
    local p = lobby("joined", "017 Chapter2_6", "Chapter 2-6")
    want("guest: the host's", p and p.id, "017") want("guest: said", p and p.cap, "Chapter 2-6") want("guest: the host is there", p and p.note, "Playing now")
    p = lobby("joined", "017 Chapter2_6")
    want("guest: at the menu", p and p.note, "Last played")
    want("a New Game with no save point yet: not the old picture", lobby("joined", "017 Chapter2_6", "Chapter 1-1"), nil)
    want("an older host", lobby("joined", "-"), nil) want("another mode", lobby("joined", "017 Chapter2_6", "-", "merc 1"), nil)
    coop8_lobby_place_own = function() return "003 Chapter2_1" end
    p = lobby("hosting", nil)
    want("host: our own", p and p.id .. " " .. p.cap, "003 Chapter 2-1")
    coop8_lobby_place_own = function() return nil end
    want("host: never played", lobby("hosting", nil), nil)
end)
coop8_session_fake, coop8_lobby_place_own = sf, own
if not ok then bad[#bad + 1] = "error: " .. tostring(err) end
return (#bad == 0 and "PASS " or "FAIL ") .. (n - #bad) .. "/" .. n .. (bad[1] and ": " .. table.concat(bad, "; ") or "")
