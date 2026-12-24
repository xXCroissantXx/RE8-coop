-- _boss_look.lua (dev only): BOSS_ID's "hp max dead copy phase form act ended clip frame last jacked" ("nil ..." when it isn't out)
local e = coop8_enemies.tracked[BOSS_ID]
if not e then return "nil" end
local function s(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
local core = s(e.up.call, e.up, "get_characterCore")
local phase, form = "-", "-"
if core then
    form = tostring(s(core.call, core, "get_formStep") or "-")
    local st = s(e.up.call, e.up, "get_status") or s(core.call, core, "get_status")
    local bc = st and s(st.call, st, "get_battleCondition")
    if bc then phase = tostring(s(bc.get_field, bc, "<battlePhase>k__BackingField") or s(bc.get_field, bc, "<phase>k__BackingField")) .. "." .. tostring(s(bc.get_field, bc, "<subPhase>k__BackingField") or s(bc.get_field, bc, "<isFinalPhase>k__BackingField")) end
end
local a = s(e.up.call, e.up, "get_actionUpdater") a = a and s(a.get_field, a, "CurrentAction")
local mo = s(e.go.call, e.go, "getComponent(System.Type)", sdk.typeof("via.motion.Motion")) local l = mo and s(mo.call, mo, "getLayer", 0)
return table.concat({ string.format("%.0f", e.dc:call("get_health")), string.format("%.0f", e.dc:call("get_maxHealth")), tostring(e.dc:call("get_isDead")), tostring(coop8_enemies.puppets[BOSS_ID] ~= nil), phase, form,
    a and a:get_type_definition():get_name() or "-", tostring(a and s(a.get_field, a, "IsActionEnd")), l and tostring(l:call("get_MotionID")) or "-", l and string.format("%.0f", l:call("get_Frame")) or "-",
    l and string.format("%.0f", l:call("get_EndFrame")) or "-", l and tostring(l:call("get_Jacked")) or "-" }, " ")
