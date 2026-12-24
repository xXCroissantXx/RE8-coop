-- _form.lua (dev only): Heisenberg's stage of the mech fight: form, which event ran, action, the boss's side in it
local e = coop8_enemies.tracked["c02_7_EnemySet_boss/em1310_SpawnInfo"] if not e then return "no boss, flow " .. tostring((coop8_story_flows() or {}).c02_7_Main) end
local c = e.up:call("get_characterCore") local o = {}
for _, n in ipairs({ "formStep", "isFinalGrapple", "isFactoryEventPlayed", "isOnFootGrapple", "isInteractPermit", "haveBigArm" }) do o[#o + 1] = n .. "=" .. tostring(c:get_field("<" .. n .. ">k__BackingField")) end
local ca = e.up:call("get_actionUpdater"):get_field("CurrentAction")
local mo = e.go:call("getComponent(System.Type)", sdk.typeof("via.motion.Motion")) local l = mo:call("getLayer", 0) local n = l:call("get_HighestWeightMotionNode")
local g = e.up:call("get_think"):get_field("GoalUpdater") local gs = {}
pcall(function() for _, w in ipairs({ "Basic", "Interrupt" }) do local x = g:get_field(w) gs[#gs + 1] = w .. ":" .. tostring(x:get_field("CurrentGoalIndex")) end end)
local core = B.player():call("getComponent(System.Type)", sdk.typeof("app.PlayerUpdaterBase"))
local p = e.go:call("get_Transform"):call("get_Position") local me = B.player():call("get_Transform"):call("get_Position")
local short = {} for _, x in ipairs(o) do if not x:find("=false$") then short[#short + 1] = x end end
local pc = B.player():call("getComponent(System.Type)", sdk.typeof("via.motion.Motion")) local pl = pc and pc:call("getLayer", 0) local pn = pl and pl:call("get_HighestWeightMotionNode")
local mine = " mybody " .. tostring(pn and pn:call("get_MotionID")) .. (pl and pl:call("get_Jacked") and " JACKED" or "")
return table.concat(short, " ") .. mine .. string.format(" act=%s/%s clip %s %.0f/%.0f hp=%.0f copy=%s jacked=%s off=%s flow=%s @%.0f,%.0f me %.0f,%.0f", tostring(ca and ca:get_type_definition():get_full_name():match("[^.]+$")), tostring(ca and ca:get_field("IsActionEnd")), tostring(n and n:call("get_MotionID")), l:call("get_Frame"), l:call("get_EndFrame"), e.dc:call("get_health"), tostring(coop8_enemies.puppets[e.id] ~= nil), tostring(l:call("get_Jacked")), tostring(e.up:call("get_think"):get_field("IsThinkOff")), tostring((coop8_story_flows() or {}).c02_7_Main), p.x, p.z, me.x, me.z)
