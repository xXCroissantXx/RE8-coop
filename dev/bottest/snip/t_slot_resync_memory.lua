-- t_slot_resync_memory.lua (bot test, review 2026-11-29 I5): the re-sync (sent when the friend comes back or loads a
-- save) tells the friend every item-use slot and picture this game has seen placed this session, also where that place
-- isn't loaded now (the friend reloaded at the crest gate while this game had moved on: the gate stayed shut there).
-- Two made-up ids are put in the memory and taken out again. Any copy. Prints "TSR PASS" or "TSR FAIL: ...".
local G = coop8_gimmicks
if not G or not G.slot_state then return "SKIP: no gimmicks script" end
local sid, pid = "sm99_999_Fake@1.0,2.0,3.0/FakeSlotPos", "sm99_999_Fake@1.0,2.0,3.0/FakePicture"
local nid = "sm99_999_Fake@1.0,2.0,3.0/FakeOpenSlot"
G.slot_state[sid], G.prog_state[pid], G.slot_state[nid] = "Success", 1, "InteractCheck"
local lines = {}
for _, p in ipairs(coop8_resync_providers or {}) do
    local ok, r = pcall(p)
    if ok and type(r) == "table" then for _, l in ipairs(r) do lines[#lines + 1] = l end end
end
G.slot_state[sid], G.prog_state[pid], G.slot_state[nid] = nil, nil, nil
local have = {}
for _, l in ipairs(lines) do have[l] = true end
local bad = {}
if not have["useslot " .. sid] then bad[#bad + 1] = "no useslot for a placed slot that isn't loaded" end
if not have["prog " .. pid .. " 1"] then bad[#bad + 1] = "no prog for a placed picture that isn't loaded" end
if have["useslot " .. nid] then bad[#bad + 1] = "useslot for a slot that was never placed" end
return #bad == 0 and "TSR PASS" or ("TSR FAIL: " .. table.concat(bad, "; "))
