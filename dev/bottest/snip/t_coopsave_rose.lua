-- t_coopsave_rose.lua (bot test, 2026-12-22): Shadows of Rose keeps its saves in slots of its own, 41 the autosave and 42 to 51 the
-- player's. The co-op save's rules hold there too: a checkpoint in the host's world never goes over the guest's own Rose
-- autosave, and neither story's saves count for the other. Pure.
local bad, n = {}, 0
local function eq(what, got, want) n = n + 1 if got ~= want then bad[#bad + 1] = what .. ": " .. tostring(got) .. " (want " .. tostring(want) .. ")" end end
local gate, pick, own, behind = coop8_coopsave_gate, coop8_coopsave_pick, coop8_coopsave_own, coop8_coopsave_behind
local E = { host = "H", stamp = 100, chapter = "Chapter10_2_3", step = 5 }
eq("her autosave, in the host's world", select(2, gate({ coop = true, slot = 41, used = true, host = "H" })), "none")
eq("her autosave, never saved yet", select(2, gate({ coop = true, slot = 41, used = false, host = "H", auto = true })), "none")
eq("her autosave, on our own", gate({ coop = false, slot = 41 }), true)
eq("an empty slot of hers", gate({ coop = true, slot = 42, used = false, host = "H" }), true)
eq("our own save of hers", select(2, gate({ coop = true, slot = 43, used = true, host = "H" })), "own")
eq("our co-op save of hers", gate({ coop = true, slot = 51, used = true, entry = E, host = "H", auto = true }), true)
eq("a slot between the two", select(2, gate({ coop = true, slot = 40, used = false, host = "H" })), "unknown")
eq("a slot past hers", select(2, gate({ coop = true, slot = 52, used = false, host = "H" })), "unknown")
local list = { [3] = { host = "H", stamp = 7, chapter = "Chapter2_1", step = 1 }, [44] = E }
eq("the pick, the main story's saves", pick(list, { [0] = 9, [3] = 7 }, "H"), 3)
eq("the pick, Rose's saves", pick(list, { [41] = 200, [44] = 100 }, "H"), 44)
eq("our own newest, Rose's saves", own(list, { [41] = 90, [44] = 100, [45] = 80 }), 41)
local back = coop8_coopsave_parse(coop8_coopsave_write_list(list))
eq("the list keeps her slot", back[44] and back[44].chapter, "Chapter10_2_3")
eq("the list keeps the main story's", back[3] and back[3].step, 1)
eq("a slot that is neither's", coop8_coopsave_parse("coopsaves 1\nslot 41 stamp 1 step 1 chapter Chapter10_1 host H\n")[41], nil)
eq("behind: an earlier step there", behind({ chapter = "Chapter10_3", step = 1, steps = { c10_2_3_Main = 3 } }, E), true)
eq("behind: past that step", behind({ chapter = "Chapter10_3", step = 1, steps = { c10_2_3_Main = 9 } }, E), false)
eq("behind: a later chapter, no step known", behind({ chapter = "Chapter10_3", step = 1, steps = {} }, E), false)
eq("behind: an earlier chapter", behind({ chapter = "Chapter10_1", step = 9, steps = {} }, E), true)
-- where a checkpoint and a load go (C as it is, put back after)
local C = coop8_coopsave
local keep = { coop = C.coop, slot = C.slot, host = C.host, auto = C.auto, next = C.next, asking = C.asking }
C.coop, C.host, C.slot = true, "H", 44
eq("a checkpoint of hers goes to the co-op save", coop8_coopsave_to_slot(41), 44)
eq("  and is a checkpoint", C.auto, true)
eq("a slot picked at a typewriter stays", coop8_coopsave_to_slot(43), 43)
eq("  and is the player's", C.auto, false)
local menu_slot = coop8_coopsave_menu_slot              -- (this test may run at the main menu, where her slots mean something else)
coop8_coopsave_menu_slot = function(slot) return slot end
coop8_coopsave_load_next(44)
eq("a Restart of hers goes to the co-op save", coop8_coopsave_to_load(41), 44)
coop8_coopsave_load_next(44)
eq("a load picked by the player stays", coop8_coopsave_to_load(43), 43)
coop8_coopsave_menu_slot = menu_slot
for _, k in ipairs({ "coop", "slot", "host", "auto", "next", "asking" }) do C[k] = keep[k] end
-- the world's text says whose story it is
eq("a world of hers", coop8_hostworld_text_rose("x\nOapp.Ch10GameRecordManager.SaveDataCh10\n"), true)
eq("the main story's", coop8_hostworld_text_rose("x\nOapp.GameRecordManager.SaveData\n"), false)
eq("none", coop8_hostworld_text_rose(nil), false)
return (#bad == 0 and "PASS " or "FAIL ") .. (n - #bad) .. "/" .. n .. (#bad > 0 and " | " .. table.concat(bad, " | ") or "")
