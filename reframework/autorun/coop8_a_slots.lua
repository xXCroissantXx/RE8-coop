-- coop8_a_slots.lua (2026-12-22): who "the friend" is, for all the other scripts. Its name puts it first: REFramework loads
-- the scripts in the order of their names, and each of them registers here what it keeps about a friend as it loads
-- (coop8_carry, coop8_check and coop8_enemies come before coop8_ghost.lua, where this was: theirs never registered on a fresh
-- start; t_three.py).

-- Parties of up to 4 (2026-12-22, docs/superpowers/specs/2026-12-22-four-players-design.md). Every script's code about
-- "the friend" is about the current one, friend 1 unless said otherwise. coop8_use(k) makes friend k (1-3) the current
-- one: each script with something of a friend's has a function in coop8_slot_swaps, f(from, to), that puts away the old
-- one's variables and takes out the new one's (it must not fail). Whoever calls coop8_use puts back what it returned;
-- coop8_each_friend(f) runs f once for each friend there is (coop8_slots_on: friend 1 always), the first error at the
-- end. With one friend nothing is ever swapped. coop8_slot_drops: f(k), friend k is gone (while k is the current one).
-- coop8_slot_data[script][k]: what is put away; friend k's goes with them.
coop8_slot_swaps, coop8_slot_drops, coop8_slot_data = coop8_slot_swaps or {}, coop8_slot_drops or {}, coop8_slot_data or {}
coop8_slot, coop8_slots_on, coop8_slot_ids = coop8_slot or 1, coop8_slots_on or { true }, coop8_slot_ids or {}
function coop8_use(k)
    local was = coop8_slot
    if k == was then return was end
    coop8_slot = k
    for _, f in pairs(coop8_slot_swaps) do f(was, k) end
    return was
end
function coop8_each_friend(f, ...)
    if not (coop8_slots_on[2] or coop8_slots_on[3]) then return f(...) end
    local back, err = coop8_slot, nil
    for k = 1, 3 do
        if coop8_slots_on[k] then
            coop8_use(k)
            local ok, e = pcall(f, ...)
            if not ok and err == nil then err = e end
        end
    end
    coop8_use(back)
    if err ~= nil then error(err, 0) end
end
-- Chapters (2026-12-22, one reading for all the scripts). A story flow's name says its chapter: c01_Main -> Chapter1,
-- c02_1_BarnMain -> Chapter2_1; Shadows of Rose (Chapter10) has up to three numbers: c10_1_Main -> Chapter10_1,
-- c10_2_3_Main -> Chapter10_2_3. nil: not a flow of a chapter's. All pure.
function coop8_flow_chapter(name)
    name = tostring(name)
    local b, c = name:match("^c10_(2)_(%d)_")
    if b then return "Chapter10_" .. b .. "_" .. c end
    b = name:match("^c10_(%d+)_")
    if b then return "Chapter10_" .. b end
    if name:find("^c03_122_") then return "Chapter3_122" end        -- (the short one after Chris's: no name for it left a friend behind, 2026-12-27)
    local a
    a, b = name:match("^c0?(%d+)_(%d)_")
    if not a then a = name:match("^c0?(%d+)_") end
    return a and "Chapter" .. a .. (b and "_" .. b or "") or nil
end
-- a chapter's place as a number (Chapter1 = 100, Chapter2_1 = 201, Chapter10_2_3 = 1002.3); 0: not a chapter
function coop8_chapter_rank(name)
    name = tostring(name)
    if name == "Chapter3_122" then return 301.5 end                  -- (between 3-1 and 3-2)
    local a, b, c = name:match("^Chapter(%d+)_?(%d*)$")
    if not a then a, b, c = name:match("^Chapter(%d+)_(%d+)_(%d)$") end
    if not a then return 0 end
    return tonumber(a) * 100 + (tonumber(b) or 0) + (c and tonumber(c) / 10 or 0)
end
function coop8_rose_chapter(name) return tostring(name):find("^Chapter10_") ~= nil end
-- Is this game in Shadows of Rose now, its own menu and its loads too? (The scene changer's view: the expansion's folder.)
local ROSE_VIEW = "/DLC05_2/"
function coop8_rose_here()
    local ok, yes = pcall(function()
        local s = sdk.get_managed_singleton("app.SceneTransitionManager")
        return tostring(s:call("get_CurrentView")):find(ROSE_VIEW, 1, true) ~= nil
    end)
    return ok and yes
end
-- at the expansion's own main menu (nothing loading)?
function coop8_rose_menu()
    local ok, yes = pcall(function()
        local s = sdk.get_managed_singleton("app.SceneTransitionManager")
        return s:call("get_CurrentView") == "DLCRoot_GE/DLC05/DLC05_2/Chapter10MainMenu" and s:call("get_isRunningTransition") ~= true
    end)
    return ok and yes
end
-- The Mercenaries (Winters' Expansion's version, coop8_mercs.lua): are we in the mode, its own menu and its loads too? What is the
-- story's alone (the world check, the kept Lei and weapons, the host's world, co-op saves) stands aside there.
function coop8_mercs_here()
    local ok, yes = pcall(function()
        local s = sdk.get_managed_singleton("app.SceneTransitionManager")
        return tostring(s:call("get_CurrentView")):find("/DLC05_1/", 1, true) ~= nil
    end)
    return ok and yes
end
local function mercs_flow()                    -- the mode's own flow: 1 its title and stage list, 3 a stage loading, 4 in one
    if not coop8_mercs_here() then return nil end
    local ok, v = pcall(function()
        local g = sdk.find_type_definition("app.MercenariesUtility"):get_method("get_CacheGameFlowManager"):call(nil)
        return g and tonumber(g:get_field("<CurrentGameFlow>k__BackingField") or g:get_field("CurrentGameFlow"))
    end)
    return ok and v or nil
end
function coop8_mercs_menu() local f = mercs_flow() return f == 1 or f == 2 end
function coop8_mercs_stage() return mercs_flow() == 4 end
-- are these chapters of two different stories (the main one, Shadows of Rose, The Mercenaries)? Not known: no
function coop8_other_story(a, b)
    if a == "Mercenaries" or b == "Mercenaries" then
        return a ~= b and (a == "Mercenaries" or coop8_chapter_rank(a) ~= 0) and (b == "Mercenaries" or coop8_chapter_rank(b) ~= 0)
    end
    if coop8_chapter_rank(a) == 0 or coop8_chapter_rank(b) == 0 then return false end
    return coop8_rose_chapter(a) ~= coop8_rose_chapter(b)
end
-- a chapter for people to read: "Chapter 2-1", "Shadows of Rose 2-3"; "-": not a chapter
function coop8_chapter_label(name)
    if name == "Mercenaries" then return "The Mercenaries" end
    if coop8_chapter_rank(name) == 0 then return "-" end
    if name == "Chapter3_122" then return "Chapter 3" end
    local rose = tostring(name):match("^Chapter10_(.+)$")
    if rose then return "Shadows of Rose " .. (rose:gsub("_", "-")) end
    return (tostring(name):gsub("^Chapter", "Chapter "):gsub("_", "-"))
end
-- the first thing f(...) gives that isn't nil or false, asked of each friend in turn (and whose it is)
function coop8_any_friend(f, ...)
    if not (coop8_slots_on[2] or coop8_slots_on[3]) then return f(...), 1 end
    local back, got, who = coop8_slot, nil, nil
    for k = 1, 3 do
        if coop8_slots_on[k] and not got then
            coop8_use(k)
            local ok, r = pcall(f, ...)
            if ok and r then got, who = r, k end
        end
    end
    coop8_use(back)
    return got, who
end
-- what a script keeps about a friend as fields of a table of its own: keys, swapped with the slot. fresh() -> a new
-- friend's values.
function coop8_slot_fields(name, t, keys, fresh)
    coop8_slot_data[name] = {}
    coop8_slot_swaps[name] = function(from, to)
        local all, o = coop8_slot_data[name], {}
        for _, key in ipairs(keys) do o[key] = t[key] end
        all[from] = o
        local s = all[to] or fresh()
        for _, key in ipairs(keys) do t[key] = s[key] end
    end
end

function coop8_many_friends() return coop8_slots_on[2] == true or coop8_slots_on[3] == true end
-- an event's text for friend k alone (with one friend: as it is, an older CoopNet knows no "@>")
function coop8_to(k, text) if k and coop8_many_friends() then return "@>" .. k .. " " .. text end return text end
-- this game is the one that decides: the session's host
function coop8_is_host_now()
    return (coop8_join_role ~= nil and coop8_join_role() == "host") or (coop8_join_forced ~= nil and coop8_join_forced() == "host")
end
-- Both games changed the same thing at once: does ours stand against friend k's? The host's does; between two guests the
-- lower id's (the two of them must come to the same answer). With one friend: the host's, as before.
function coop8_wins_over(k)
    local host = coop8_enemies_is_host ~= nil and coop8_enemies_is_host() == true
    if host or (k or 1) == 1 or not coop8_many_friends() then return host end
    return coop8_lower_id(coop8_my_id, coop8_slot_ids[k])
end
function coop8_lower_id(a, b)
    a, b = tostring(a or ""), tostring(b or "")
    if #a ~= #b then return #a < #b end
    return a < b
end
-- The same at the host, between two guests: friend `from` changed what friend `last` had changed `ago` s before. The one with
-- the lower id's stands, as the two of them decide it. Pure but for the ids.
function coop8_guests_crossed(from, last, ago)
    return last ~= nil and last ~= from and ago < 2.0 and coop8_many_friends() and coop8_is_host_now()
        and coop8_lower_id(coop8_slot_ids[last], coop8_slot_ids[from])
end

-- Who may say what (used by coop8_ghost.lua's coop8_ev_dispatch): the words any friend may say, those the host's game takes
-- from any guest, and the snapshot handlers that take any friend's.
coop8_ev_any, coop8_ev_host, coop8_snapshot_any = coop8_ev_any or {}, coop8_ev_host or {}, coop8_snapshot_any or {}
function coop8_ev_words(set, words) for w in words:gmatch("%S+") do set[w] = true end end
