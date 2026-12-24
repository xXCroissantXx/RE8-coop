-- _dragon.lua (dev only): the dragon's own notes: BOSS_ID
local e = coop8_enemies.tracked[BOSS_ID] if not e then return "not here" end
local function s(f, ...) local ok, r = pcall(f, ...) if ok then return r end return "err" end
local core = e.up:call("get_characterCore") local st = core:get_field("cachedIEm1230Status")
local th = e.up:call("get_think") local o = {}
for _, n in ipairs({ "corridorMainFlowNo", "corridorHealth", "corridorActionType", "corridorWalkTime", "zoneMyAreaNo", "zonePlayerAreaNo", "zonePlayerAreaSubNo", "zoneRequestedThinkOrderHash", "isRequestAttackHitWait",
    "isRequestAttackHitGrapple", "isActionTowerDestroy", "isRequestedTowerDestroy", "isReadyToChangeThinkOrder", "isActionReentry", "isEnableDie", "isCorridorToActionCheck", "isRequestVoiceCorridorFirstFlow" }) do
    o[#o + 1] = n .. "=" .. tostring(s(st.call, st, "get_" .. n))
end
local a, info, l = coop8_enemies.own_move(e)
o[#o + 1] = "think=" .. tostring(s(th.call, th, "get_Enabled")) .. " act=" .. (a and a:get_type_definition():get_name() or "-") .. " ended=" .. tostring(a and a:get_field("IsActionEnd")) .. " frame=" .. tostring(l and math.floor(l:call("get_Frame")))
    .. " jacked=" .. tostring(l and l:call("get_Jacked")) .. " copy=" .. tostring(coop8_enemies.puppets[BOSS_ID] ~= nil) .. " hp=" .. tostring(e.dc:call("get_health"))
local p, q = e.go:call("get_Transform"):call("get_Position"), B.player():call("get_Transform"):call("get_Position")
return table.concat(o, " ") .. string.format(" she %.1f %.1f %.1f me %.1f %.1f %.1f", p.x, p.y, p.z, q.x, q.y, q.z)
