-- t_coopsave_rules.lua (dev test, pure): the list of co-op saves and which slot may be written (coop8_coopsave.lua).
local gate, listed, parse, write = coop8_coopsave_gate, coop8_coopsave_listed, coop8_coopsave_parse, coop8_coopsave_write_list
local pick, own, behind = coop8_coopsave_pick, coop8_coopsave_own, coop8_coopsave_behind
if not (gate and listed and parse and write and pick and own and behind) then return "FAIL coop8_coopsave's rules missing" end
local out, bad = {}, 0
local function check(what, got, want)
    local ok = got == want
    if not ok then bad = bad + 1 end
    out[#out + 1] = (ok and "ok   " or "BAD  ") .. what .. ": " .. tostring(got) .. (ok and "" or " (wanted " .. tostring(want) .. ")")
end
local function g(s) local ok, why = gate(s) return ok == true and "write" or tostring(why) end
local E = { host = "h1", stamp = 50, chapter = "Chapter2_2", step = 300 }
-- may this slot be written?
check("an ordinary save, as ever", g({ coop = false, slot = 0, used = true }), "write")
check("the own game over any slot", g({ coop = false, slot = 7, used = true, entry = E }), "write")
check("never the own autosave", g({ coop = true, slot = 0, used = true, auto = true, host = "h1" }), "none")
check("not even an empty one", g({ coop = true, slot = 0, used = false, auto = true, host = "h1" }), "none")
check("an own save", g({ coop = true, slot = 3, used = true, host = "h1" }), "own")
check("an empty slot", g({ coop = true, slot = 5, used = false, host = "h1" }), "write")
check("the last slot, empty", g({ coop = true, slot = 20, used = false, host = "h1" }), "write")
check("the co-op save", g({ coop = true, slot = 7, used = true, entry = E, host = "h1" }), "write")
check("another host's", g({ coop = true, slot = 7, used = true, entry = E, host = "h2" }), "host")
check("no host known", g({ coop = true, slot = 7, used = true, entry = E }), "host")
check("an empty slot, no host known", g({ coop = true, slot = 5, used = false }), "unknown")
check("a checkpoint of a host who is behind", g({ coop = true, slot = 7, used = true, entry = E, host = "h1", auto = true, behind = true }), "behind")
check("a typewriter then", g({ coop = true, slot = 7, used = true, entry = E, host = "h1", auto = false, behind = true }), "write")
check("not known whether it's used", g({ coop = true, slot = 5, host = "h1" }), "unknown")
check("slot 21", g({ coop = true, slot = 21, used = false, host = "h1" }), "unknown")
check("slot -1", g({ coop = true, slot = -1, used = false, host = "h1" }), "unknown")
check("no slot", g({ coop = true, used = false, host = "h1" }), "unknown")
check("a slot that isn't whole", g({ coop = true, slot = 5.5, used = false, host = "h1" }), "unknown")
-- the list
check("listed", listed({ [7] = E }, 7, 50), E)
check("stamp moved: the player's own now", listed({ [7] = E }, 7, 51), nil)
check("no stamp", listed({ [7] = E }, 7, nil), nil)
check("no such slot", listed({ [7] = E }, 8, 50), nil)
local back = parse(write({ [7] = E, [20] = { host = "direct", stamp = 639012345678901234, chapter = "Chapter3_1", step = 0 } }))
check("written and read: host", back[7] and back[7].host, "h1")
check("  stamp", back[7] and back[7].stamp, 50)
check("  a long stamp, whole", back[20] and back[20].stamp, 639012345678901234)
check("  chapter", back[7] and back[7].chapter, "Chapter2_2")
check("  step", back[7] and back[7].step, 300)
check("Windows line ends", (parse("coopsaves 1\r\nslot 7 stamp 50 step 300 chapter Chapter2_2 host h1\r\n")[7] or {}).host, "h1")
for _, t in ipairs({ { "nothing", nil }, { "junk", "junk" }, { "another version", "coopsaves 2\nslot 7 stamp 50 step 300 chapter Chapter2_2 host h1" },
    { "slot 0", "coopsaves 1\nslot 0 stamp 50 step 300 chapter Chapter2_2 host h1" }, { "slot 21", "coopsaves 1\nslot 21 stamp 50 step 300 chapter Chapter2_2 host h1" },
    { "half a line", "coopsaves 1\nslot 7 stamp 50 step" } }) do
    check("not a list: " .. t[1], next(parse(t[2])), nil)
end
-- which one to load
local two = { [7] = E, [9] = { host = "h1", stamp = 60, chapter = "Chapter2_2", step = 300 } }
check("that host's newest", pick(two, { [7] = 50, [9] = 60 }, "h1"), 9)
check("the newer one saved over by the player", pick(two, { [7] = 50, [9] = 99 }, "h1"), 7)
check("another host: none", pick(two, { [7] = 50, [9] = 60 }, "h2"), nil)
check("any host", pick(two, { [7] = 50, [9] = 60 }, nil), 9)
check("stamps unknown: none", pick(two, nil, "h1"), nil)
check("the newest own save", own({ [7] = E }, { [0] = 40, [3] = 45, [7] = 50 }), 3)
check("  a listed slot with another stamp isn't called our own", own({ [7] = E }, { [0] = 40, [3] = 45, [7] = 99 }), 3)
check("none at all", own({}, {}), nil)
check("own, stamps unknown", own({}, nil), nil)
-- is the host's world behind the co-op save?
check("an earlier step", behind({ chapter = "Chapter2_2", step = 200 }, E), true)
check("the same step", behind({ chapter = "Chapter2_2", step = 300 }, E), false)
check("an earlier chapter", behind({ chapter = "Chapter2_1", step = 900 }, E), true)
check("a later chapter", behind({ chapter = "Chapter2_4", step = 0 }, E), false)
check("chapter unknown", behind({ step = 300 }, E), true)
check("step unknown", behind({ chapter = "Chapter2_2" }, E), true)
check("a name that is no chapter", behind({ chapter = "Title", step = 900 }, E), true)
-- The village goes back and forth (2-2 -> 2-6 -> 2-3 -> 2-6 -> 2-4 -> 2-6 -> 2-8 -> 2-6 -> 2-5 -> 2-7): the chapters' numbers are not
-- the story's order. The world's own progress list (steps: every flow's step, kept for the chapters it isn't in) says how far
-- it went in the save's chapter. (2026-12-17: a co-op save last written in the hub refused every checkpoint in 2-3, 2-4, 2-5.)
local HUB = { host = "h1", stamp = 60, chapter = "Chapter2_6", step = 300 }
local SIDE = { host = "h1", stamp = 61, chapter = "Chapter2_3", step = 1900 }
check("a side area after the hub's save", behind({ chapter = "Chapter2_3", step = 100, steps = { c02_6_Main = 300, c02_3_Main = 100 } }, HUB), false)
check("a side area, the hub went on since", behind({ chapter = "Chapter2_4", step = 0, steps = { c02_6_Main = 700, c02_4_Main = 0 } }, HUB), false)
check("a side area before the hub's save", behind({ chapter = "Chapter2_3", step = 100, steps = { c02_6_Main = 200, c02_3_Main = 100 } }, HUB), true)
check("the hub after the side area's save", behind({ chapter = "Chapter2_6", step = 500, steps = { c02_6_Main = 500, c02_3_Main = 1900 } }, SIDE), false)
check("the hub before the side area's save", behind({ chapter = "Chapter2_6", step = 200, steps = { c02_6_Main = 200, c02_3_Main = 0 } }, SIDE), true)
check("the side area itself, earlier", behind({ chapter = "Chapter2_3", step = 900, steps = { c02_6_Main = 300, c02_3_Main = 900 } }, SIDE), true)
check("the castle, the hub not reached", behind({ chapter = "Chapter2_2", step = 900, steps = { c02_6_Main = 0, c02_2_Main = 900 } }, { host = "h1", stamp = 62, chapter = "Chapter2_6", step = 0 }), true)
check("steps read as text", behind({ chapter = "Chapter2_3", step = 100, steps = { c02_6_Main = "300" } }, HUB), false)
check("the save's chapter not in the list: by number", behind({ chapter = "Chapter2_7", step = 0, steps = { c02_7_Main = 0 } }, HUB), false)
check("Chapter 3-122's own flow", behind({ chapter = "Chapter3_2", step = 0, steps = { c03_122_Main = 300 } }, { host = "h1", stamp = 63, chapter = "Chapter3_122", step = 300 }), false)
check("a finished game, whatever the list says", behind({ chapter = "Chapter2_6", step = 900, steps = { c02_6_Main = 900 } }, { host = "h1", stamp = 64, chapter = "TheEnd", step = 0 }), true)
-- audit 2026-12-18 ---------------------------------------------------------------------------------------------------------
-- When the progress list says nothing about the save's chapter (the world made no step there; the stronghold, 2-8, has no main
-- flow at all: read on bot B, 73 flows, never-entered ones at 0), the chapters' NUMBERS decided: the hub (2_6) counted as later
-- than 2-3 / 2-4 / 2-5 and the stronghold as later than 2-5 / 2-7, so a checkpoint could go over a later co-op save, and a save
-- made in the stronghold refused every checkpoint in the factory and after. Now the order the story first enters them.
local function S(ch, step) return { host = "h1", stamp = 70, chapter = ch, step = step } end
check("the hub's first visit, the side area's save at its first step", behind({ chapter = "Chapter2_6", step = 200, steps = { c02_6_Main = 200, c02_3_Main = 0 } }, S("Chapter2_3", 0)), true)
check("the hub, the factory's flow missing from the list", behind({ chapter = "Chapter2_6", step = 300, steps = { c02_6_Main = 300 } }, S("Chapter2_5", 2200)), true)
check("the hub, no list at all", behind({ chapter = "Chapter2_6", step = 300 }, S("Chapter2_5", 2200)), true)
check("the stronghold before the factory's save", behind({ chapter = "Chapter2_8", step = 0, steps = { c02_5_Main = 0, c02_6_Main = 1200 } }, S("Chapter2_5", 0)), true)
check("the stronghold before the last village part's save", behind({ chapter = "Chapter2_8", step = 0, steps = { c02_7_Main = 0 } }, S("Chapter2_7", 0)), true)
check("the stronghold after the reservoir's save", behind({ chapter = "Chapter2_8", step = 0, steps = { c02_4_Main = 1500 } }, S("Chapter2_4", 1200)), false)
check("the factory after the stronghold's save", behind({ chapter = "Chapter2_5", step = 100, steps = { c02_5_Main = 100, c02_6_Main = 1300 } }, S("Chapter2_8", 0)), false)
check("the last village part after the stronghold's save", behind({ chapter = "Chapter2_7", step = 0, steps = { c02_7_Main = 0 } }, S("Chapter2_8", 0)), false)
check("the hub after the stronghold's save: not known, so behind", behind({ chapter = "Chapter2_6", step = 1400, steps = { c02_6_Main = 1400 } }, S("Chapter2_8", 0)), true)
check("the reservoir before the stronghold's save", behind({ chapter = "Chapter2_4", step = 900, steps = { c02_4_Main = 900 } }, S("Chapter2_8", 0)), true)
check("Chris after the village's last save", behind({ chapter = "Chapter3_1", step = 0, steps = { c03_1_Main = 0, c02_7_Main = 0 } }, S("Chapter2_7", 0)), false)
check("the village before Chris's save", behind({ chapter = "Chapter2_7", step = 500, steps = { c03_1_Main = 0, c02_7_Main = 500 } }, S("Chapter3_1", 0)), true)
check("Chapter 3-2 after the scene's save at its first step", behind({ chapter = "Chapter3_2", step = 0, steps = { c03_122_Main = 0 } }, S("Chapter3_122", 0)), false)
check("the castle before the hub's save", behind({ chapter = "Chapter2_2", step = 900 }, S("Chapter2_6", 0)), true)
-- The list file is the only record of which slots are co-op saves: one that didn't read (cut off, empty, or opened and saved
-- by an editor with a byte-order mark) made every co-op save "the player's own" - loaded as that, its checkpoints go to the
-- autosave. Now a copy is kept (coop8_coopsaves_backup.txt) and read when the list doesn't.
local read_list = coop8_coopsave_read_list
if not read_list then check("coop8_coopsave_read_list", nil, "a function") else
    local good = "coopsaves 1\nslot 7 stamp 50 step 300 chapter Chapter2_2 host h1\n"
    local older = "coopsaves 1\nslot 9 stamp 40 step 100 chapter Chapter2_1 host h1\n"
    local function from(main, backup) local l, which = read_list(main, backup) return which .. ":" .. (l[7] and "7" or "") .. (l[9] and "9" or "") end
    check("the list as it is", from(good, older), "main:7")
    check("the list with a byte-order mark", from("\239\187\191" .. good, nil), "main:7")
    check("an empty file: the copy", from("", older), "backup:9")
    check("a cut-off file (no first line): the copy", from("slot 7 stamp 50 st", older), "backup:9")
    check("no file: the copy", from(nil, older), "backup:9")
    check("an emptied list stays empty (a slot taken off it)", from("coopsaves 1\n", older), "main:")
    check("neither", from(nil, nil), "none:")
    check("neither reads", from("junk", "junk"), "none:")
end
-- A save was loaded and the game doesn't say which slot (the field unreadable, or still -1 with no table to look in): it was
-- taken for the player's own. If it is a co-op save, its world's checkpoints then go over the player's autosave. Now: with no
-- co-op save on the list it is the player's own; with any, nothing is saved till the next load says which it is.
local kind = coop8_coopsave_loaded_kind
if not kind then check("coop8_coopsave_loaded_kind", nil, "a function") else
    local L7 = { [7] = E }
    local function k(list, stamps, slot) local what, n = kind(list, stamps, slot) return tostring(what) .. ":" .. tostring(n) end
    check("a listed slot, its stamp", k(L7, { [0] = 40, [7] = 50 }, 7), "coop:7")
    check("a listed slot, another stamp", k(L7, { [0] = 40, [7] = 51 }, 7), "changed:7")
    check("a listed slot, stamps unknown", k(L7, nil, 7), "coop:7")
    check("the autosave", k(L7, { [0] = 40, [7] = 50 }, 0), "own:0")
    check("an own slot", k(L7, { [3] = 45, [7] = 50 }, 3), "own:3")
    check("-1: the newest, a co-op save", k(L7, { [0] = 40, [7] = 50 }, -1), "coop:7")
    check("-1: the newest, our own", k(L7, { [0] = 60, [7] = 50 }, -1), "own:0")
    check("-1 and no table, a co-op save listed: in doubt", k(L7, nil, -1), "doubt:nil")
    check("no slot, a co-op save listed: in doubt", k(L7, { [0] = 40, [7] = 50 }, nil), "doubt:nil")
    check("no slot, no co-op save at all: our own", k({}, nil, nil), "own:nil")
    check("-1 and no table, no co-op save at all: our own", k({}, nil, -1), "own:nil")
    check("a slot that isn't a number", k(L7, { [7] = 50 }, "7"), "doubt:nil")
end
local text = (bad == 0 and "PASS " or "FAIL ") .. (#out - bad) .. "/" .. #out
if bad > 0 then for _, l in ipairs(out) do if l:sub(1, 3) == "BAD" then text = text .. " | " .. l end end end
return text
