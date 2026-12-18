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
local text = (bad == 0 and "PASS " or "FAIL ") .. (#out - bad) .. "/" .. #out
if bad > 0 then for _, l in ipairs(out) do if l:sub(1, 3) == "BAD" then text = text .. " | " .. l end end end
return text
