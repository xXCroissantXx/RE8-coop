-- t_out_in_scene.lua (dev test, review M3 2026-11-29): "it came out in a scene here" is forgotten once that spawn
-- point isn't out any more, so a later "finished" from the friend is judged afresh. Marks a spawn point that is
-- loaded here but not out (E.live, not spawned) as having come out in a scene; within a second the mark is gone.
-- Needs a loaded spawn point that isn't out (any area with enemies not met yet). Answers "running", then TOS.result.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local E = coop8_enemies
if not (E and E.live and E.out_in_scene) then return "FAIL coop8_enemies state missing" end
local pick
for id, l in pairs(E.live) do
    if safe(l.info.call, l.info, "get_isSpawned") ~= true then pick = id break end
end
if not pick then return "SKIP no loaded spawn point that isn't out here" end
local ME = { id = pick, t0 = os.clock() }
TOS = ME
E.out_in_scene[pick] = true
re.on_frame(function()
    if TOS ~= ME or ME.result then return end
    if os.clock() - ME.t0 < 1.2 then return end
    local still = E.out_in_scene[pick] == true
    E.out_in_scene[pick] = nil
    ME.result = (still and "FAIL the mark stayed" or "PASS the mark went") .. " (" .. pick .. ")"
end)
return "running: read TOS.result after 1.5 s (" .. pick .. ")"
