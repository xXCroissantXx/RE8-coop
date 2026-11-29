-- t_blink.lua (dev test): the friend's body blinks (owner 2026-11-29: "can you also add blinking onto the character").
-- Third-person Ethan's own face (bot A): an upper eyelid goes ~1 cm down and back, ~one blink every 2-3 s. Over
-- TB_SECS s (default 12) the body's face part's L_UpperEyelid must dip > 6 mm below its open place at least twice,
-- and sit within 1.5 mm of open most of the time. Reads after drawing (TBL.result).
local root = coop8_ghost_body()
if not root then return "SKIP: no friend's body here" end
local tr
local ch = root:call("get_Transform"):call("get_Child")
while ch do local g = ch:call("get_GameObject") if g:call("get_Name") == "coop8_friend_Face" then tr = ch end ch = ch:call("get_Next") end
local j = tr and tr:call("getJointByName", "L_UpperEyelid")
if not j then return "FAIL no face part / eyelid" end
local OPEN_Y = 0.0635      -- third-person Ethan's open upper lid (local to Head)
local ME = { t0 = os.clock(), n = 0, open = 0, dips = 0, low = false, min = 1 }
TBL = ME
re.on_frame(function()
    if TBL ~= ME or ME.result then return end
    local y = j:call("get_LocalPosition").y
    ME.n = ME.n + 1
    if y < ME.min then ME.min = y end
    if math.abs(y - OPEN_Y) < 0.0015 then ME.open = ME.open + 1 end
    local low = y < OPEN_Y - 0.006
    if low and not ME.low then ME.dips = ME.dips + 1 end
    ME.low = low
    if os.clock() - ME.t0 > (TB_SECS or 12) then
        local share = ME.open / math.max(1, ME.n)
        ME.result = ((ME.dips >= 2 and share > 0.8) and "PASS" or "FAIL") .. string.format(
            " the friend's body blinked %d times in %d s (lowest lid %.4f, open %.4f), open %.0f%% of %d frames (want 2+, 80%%+)",
            ME.dips, TB_SECS or 12, ME.min, OPEN_Y, share * 100, ME.n)
    end
end)
return "watching " .. (TB_SECS or 12) .. " s"
