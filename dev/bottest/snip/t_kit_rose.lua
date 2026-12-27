-- t_kit_rose.lua (bot test, 2026-12-22): the record of our Lei, weapons and upgrades (coop8_kit.lua) is the main story's. Shadows
-- of Rose has no merchant and a bag of its own: a new game or a load of hers leaves the record and its marks as they are.
local K = coop8_kit
local here, own = coop8_rose_here, coop8_own_new_game
local keep = { reset = K.reset, wanted = K.wanted, retry_t = K.retry_t, rec = K.rec, applied = K.applied, read_t = K.read_t, player = K.player, run = K.run }
local runs, own_file = fs.read("coop8_kit_runs.txt"), coop8_kit_own_file()
local own_text = fs.read(own_file)
local bad = {}
local ok, err = pcall(function()
    coop8_own_new_game = function() return true end
    coop8_rose_here = function() return true end
    K.reset, K.wanted, K.retry_t = false, false, nil
    coop8_kit_on_jump("new")
    if K.reset then bad[#bad + 1] = "a new game of hers wipes the record" end
    coop8_kit_on_jump("load")
    if K.wanted then bad[#bad + 1] = "a load of hers wants the record put back" end
    K.rec, K.applied, K.read_t = {}, false, 0
    coop8_bag_jobs.kit()
    if next(K.rec) ~= nil or K.applied then bad[#bad + 1] = "her bag goes into the record" end
    coop8_rose_here = function() return false end
    coop8_kit_on_jump("new")
    if not K.reset then bad[#bad + 1] = "a new game of the main story doesn't start the record afresh" end
end)
coop8_rose_here, coop8_own_new_game = here, own
for _, k in ipairs({ "reset", "wanted", "retry_t", "rec", "applied", "read_t", "player", "run" }) do K[k] = keep[k] end
fs.write("coop8_kit_runs.txt", runs or "runs 1\nnow " .. K.run .. "\n")
if own_text then fs.write(own_file, own_text) end
if not ok then return "FAIL " .. tostring(err) end
return #bad == 0 and "PASS 5" or "FAIL " .. table.concat(bad, " | ")
