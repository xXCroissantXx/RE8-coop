-- t_inv_diag.lua (dev test, ~3 s): Tab pressed in play with the inventory not showing 1.5 s later puts the game's state
-- that decides it in the log (playtest 2026-11-30: the friend's inventory wouldn't open after rejoining; not seen since
-- v0.5.3, not reproduced on the bots). The press is a stand-in (coop8_items.inv_key_down): nothing opens, so it fires.
local I = coop8_items
if not (I and I.inv_key_down) then return "FAIL t_inv_diag: no coop8_items.inv_key_down" end
local ME = { t0 = os.clock(), orig = I.inv_key_down, orig_shift = I.inv_shift_down }
TID = ME
I.inv_diag_t, I.inv_diag_last = nil, nil
I.inv_key_down = function() return os.clock() - ME.t0 < 0.2 end          -- held for 0.2 s
-- (2026-12-20) Shift held with it: Shift+Tab is Steam's overlay, which takes the Tab (bots: overlay up, no inventory)
I.inv_shift_down = function() return true end
re.on_frame(function()
    if TID ~= ME or ME.result then return end
    if os.clock() - ME.t0 < 3 then return end
    I.inv_key_down, I.inv_shift_down = ME.orig, ME.orig_shift
    local d = I.inv_diag_last or ""
    local ok = d:find("restraints") and d:find("flows") and d:find("inventory") and d:find("ours") and d:find("clips %d+:%d+")
        and d:find("Shift held true")
    ME.result = (ok and "PASS" or "FAIL") .. " t_inv_diag: " .. (d ~= "" and d or "nothing logged")
end)
return "running: read TID.result after 3 s"
