-- t_gun_player.lua (dev test, review M8 2026-11-29): when our player object changes (a load makes a new one), the
-- friend's weapon models kept for later are forgotten at once, also when none is in hand (before, only the model in
-- hand noticed, and a kept one was found dead by get_Transform throwing). The friend shows the handgun, then puts it
-- away (kept, not in hand); the player change is stood in for by a different remembered player; the cache must be
-- empty within a second and the real player remembered. The kept model is destroyed by the test afterwards (in a real
-- load the game destroys it). Answers "running", then TGP2.result.
local W = coop8_weapons
if not (W and W.F) then return "FAIL coop8_weapons missing" end
local F = W.F
local function send(m) for _, h in ipairs(coop8_event_handlers) do pcall(h, m) end end
local ME = { t0 = os.clock(), step = 1 }
TGP2 = ME
send("wequip ri3046_Inventory Character/It/it02/000/it02_000_Handgun_01 R_Wep -0.0814 -0.0371 0.0164 -0.59472 0.46465 0.36686 -0.54390")
re.on_frame(function()
    if TGP2 ~= ME or ME.result then return end
    local t = os.clock() - ME.t0
    if ME.step == 1 and t > 1.0 then
        send("wequip -")                                   -- put away: kept in the cache, none in hand
        ME.step = 2
    elseif ME.step == 2 and t > 1.6 then
        ME.kept = {}
        for _, e in pairs(F.cache or {}) do if e.go then ME.kept[#ME.kept + 1] = e.go end end
        ME.real = F.player_key
        F.player_key = 12345                               -- "our player changed"
        ME.step = 3
    elseif ME.step == 3 and ME.left == nil and F.player_key ~= 12345 then
        -- counted in the first frame the change was seen (a connected friend's next weapon line may build one again
        -- right after: bots 2026-11-30, A's own weapon)
        local n = 0
        for _ in pairs(F.cache or {}) do n = n + 1 end
        ME.left = n
    elseif ME.step == 3 and t > 2.8 then
        local left = ME.left or -1
        local bad = {}
        if #ME.kept == 0 then bad[#bad + 1] = "no model was kept after putting it away" end
        if ME.real == nil then bad[#bad + 1] = "the player wasn't remembered (F.player_key nil)" end
        if left ~= 0 then bad[#bad + 1] = (left < 0 and "the change was never seen" or (left .. " models still kept")) end
        if F.player_key == 12345 or F.player_key ~= ME.real then bad[#bad + 1] = "the real player isn't remembered again" end
        for _, go in ipairs(ME.kept) do pcall(go.call, go, "destroy", go) end
        ME.result = (#bad == 0 and "PASS" or ("FAIL " .. table.concat(bad, "; "))) ..
            string.format(" (kept %d before, %d after the player changed)", #ME.kept, left)
    end
end)
return "running: read TGP2.result after 3 s"
