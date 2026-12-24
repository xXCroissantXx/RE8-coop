-- _mech_dc.lua (dev only): the mech's own damage controller next to our player's. DO="kill" hurts it to death first, DO="hurt" a bit
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local out = {}
local function s(f, ...) local ok, r = pcall(f, ...) return ok and r end
for _, c in ipairs(coop8_elements(sc:call("findComponents(System.Type)", sdk.typeof("app.CannonRoaderConfigure")))) do
    local u = c:call("get_GameObject"):call("getComponent(System.Type)", sdk.typeof("app.CharacterUpdater")) local core = u and u:call("get_characterCore") local dc = core and core:call("get_damageController")
    if dc and DO then dc:call("addManualDamage(via.GameObject, System.Single)", B.player(), DO == "kill" and 100000.0 or 100.0) end
    out[#out + 1] = dc and string.format("mech %s hp %.0f/%.0f dead %s core.dead %s", tostring(c:call("get_GameObject"):call("get_DrawSelf")), dc:call("get_health"), dc:call("get_maxHealth"),
        tostring(dc:call("get_isDead")), tostring(core:get_field("IsDead"))) or "mech without dc"
end
DO = nil
local st = nil
for _, c in ipairs(coop8_elements(B.player():call("get_Components"))) do st = st or s(c.call, c, "get_playerstatus") end
local pd = st and st:call("get_damageController")
out[#out + 1] = pd and string.format("player hp %.0f/%.0f dead %s over %s", pd:call("get_health"), pd:call("get_maxHealth"), tostring(pd:call("get_isDead")), tostring(st:call("get_isGameOver"))) or "no player dc"
out[#out + 1] = "downed " .. tostring(coop8_revive.downed) .. " friend_down " .. tostring(coop8_revive.friend_down) .. " downs " .. tostring(coop8_revive.downs) .. " ride " .. tostring(coop8_mech.riding)
return table.concat(out, " | ")
