-- t_state_takes.lua (ruletest: gimmicks): a state whose actions take the player is only its own player's; one that only moves the prop is shared
local bad, n = {}, 0
local function is(name, acts, want) n = n + 1 local got = coop8_gimmicks_takes_player(acts) if got ~= want then bad[#bad + 1] = name .. ": " .. tostring(got) end end
is("the lift's lever pulled (Event_Up)", { "app.PropsSaveStateMarkerAction", "app.InteractEventSet" }, true)
is("its lever at rest (End2)", { "app.RequestChangeMotionFsmStateAction" }, false)
is("its lever's animation", { "via.motion.Fsm2ActionPlayMotion" }, false)
is("the marker of a slot's event, no event itself", { "app.InteractEventSetParam" }, false)
is("nothing", {}, false)
return #bad == 0 and "PASS " .. n .. " checks" or ("FAIL " .. table.concat(bad, "; "))
