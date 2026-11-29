-- t_eresync_validate.lua (bot test, review 2026-11-29 I3): the enemies' re-sync never touches an enemy the scene didn't
-- confirm just now (the file's SAFETY RULE: a call on an enemy the story destroyed froze three games). An enemy entry
-- that isn't in the scene (as after a story KillOperation) and a spawn point that isn't either are put in the lists;
-- the re-sync must validate first and so never call them. Any copy. Prints "TEV PASS" or "TEV FAIL: ...".
local E = coop8_enemies
if not E then return "SKIP: no enemies script" end
local touched = {}
local function trap(name)
    return setmetatable({}, { __index = function(_, k) touched[#touched + 1] = name .. "." .. tostring(k) return function() return 50 end end })
end
E.tracked["zz_fake_gone"] = { id = "zz_fake_gone", dead = false, dc = trap("dc"), addr = 1, hp = 100, sent_t = 0 }
E.live = E.live or {}
E.live["zz_fake_live"] = { info = trap("info") }
local t0 = os.clock()
while os.clock() - t0 < 0.004 do end            -- past validate's same-frame cache (2 ms)
local lines = {}
for _, p in ipairs(coop8_resync_providers or {}) do
    local ok, r = pcall(p)
    if ok and type(r) == "table" then for _, l in ipairs(r) do lines[#lines + 1] = l end end
end
E.tracked["zz_fake_gone"] = nil
if E.live then E.live["zz_fake_live"] = nil end
local bad = {}
if #touched > 0 then bad[#bad + 1] = "called on unconfirmed enemies: " .. table.concat(touched, " ") end
for _, l in ipairs(lines) do if l:find("zz_fake", 1, true) then bad[#bad + 1] = "sent " .. l end end
return #bad == 0 and "TEV PASS" or ("TEV FAIL: " .. table.concat(bad, "; "))
