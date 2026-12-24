-- _eveline.lua (dev only): Rose's last boss (em1900) and our player's own part of the finale, on one line. EV_DO = "phase <Name>" | "freeze": what a player does
local function s(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
local o = {}
for id, e in pairs(coop8_enemies.tracked) do if id:find("em1900", 1, true) and coop8_alive(e.go) then
    local a = s(e.up.call, e.up, "get_actionUpdater") a = a and s(a.get_field, a, "CurrentAction")
    local core = s(e.up.call, e.up, "get_characterCore")
    o[#o + 1] = string.format("%s hp=%.0f act=%s ended=%s fac=%s", coop8_enemies.puppets[id] and "copy" or "runs", e.dc:call("get_health"), a and a:get_type_definition():get_name() or "-",
        tostring(a and s(a.get_field, a, "IsActionEnd")), tostring(core and s(core.call, core, "get_FinalAttackCounter")))
    if a and a:get_type_definition():get_name():find("Charge") then
        for _, f in ipairs({ "TriggerAttack", "TriggerAttackHit", "TriggerGameOver", "Ordered", "Rno" }) do o[#o + 1] = f .. "=" .. tostring(s(a.get_field, a, f)) end
    end
end end
local st
for _, c in ipairs(coop8_elements(B.player():call("get_Components"))) do
    local td = c:get_type_definition()
    if td:get_full_name():find("ESPStatus") then st = c end
    if not st and td:get_full_name():find("Updater") then
        local rc = s(c.get_field, c, "<playerContainer>k__BackingField")
        st = rc and s(rc.get_field, rc, "<pl3000ESPStatusController>k__BackingField") or nil
    end
end
if not st then o[#o + 1] = "NO ESP" end
if st then
    local P = sdk.find_type_definition("app.Pl3000BattleEm1900Phase")
    local h, name = st:get_field("CurrentBattleEm19000PhaseHash"), "?"
    for _, n in ipairs({ "None", "Start", "Dying1", "Dying2", "PowerUP", "WaitFinish", "Finish", "FinishEvent" }) do
        if P:get_field(n .. "Hash"):get_data(nil) == h then name = n end
        if EV_DO == "phase " .. n then o[#o + 1] = "SET " .. tostring(pcall(st.call, st, "setBattleEm19000Phase", P:get_field(n .. "Hash"):get_data(nil))) EV_DO = nil end
    end
    if EV_DO == "finish" then o[#o + 1] = "FINISH " .. tostring(pcall(st.call, st, "startBattleEm1900FinishEvent")) EV_DO = nil end
    o[#o + 1] = "| me=" .. name
    for _, m in ipairs({ "get_hasActivatedESPPillarPowerful", "get_isBattleEm1900DyingPhase", "get_isBattleEm1900FinishEvent", "get_canUseESPFreezeForEnemy", "getCurrentESPEnergy", "get_isBattleEm1900ForbiddenFreezePhase" }) do
        o[#o + 1] = m:gsub("get_", ""):gsub("isBattleEm1900", ""):gsub("getCurrentESP", "") .. "=" .. tostring(s(st.call, st, m)) end
end
o[#o + 1] = "| scene " .. tostring(coop8_event_running(os.clock())) .. " boss flow " .. tostring((coop8_story_flows() or {})["c10_4_Boss"])
return table.concat(o, " ")
