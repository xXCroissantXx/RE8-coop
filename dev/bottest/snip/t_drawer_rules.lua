-- t_drawer_rules.lua (dev test, pure, owner 2026-12-23: "when collecting ammo from drawers both players should be able to get their own pick
-- up"): a drawer (well, toilet, cupboard: app.PropsDrawerOrder) opened or shut here is told, once, and not when the friend's was put on ours.
local bad = {}
local function want(what, got, w) if got ~= w then bad[#bad + 1] = what .. ": " .. tostring(got) .. " not " .. tostring(w) end end
local S, T = coop8_gimmicks_drawer_send, coop8_gimmicks_drawer_take
if not (S and T) then return "FAIL coop8_gimmicks_drawer_send / _take missing" end
want("opened here", S(false, true, false, true), 1)
want("shut here", S(true, false, false, true), 0)
want("as it was", S(true, true, false, true), nil)
want("first look at it", S(nil, true, false, true), nil)
want("the friend's put on ours", S(false, true, true, true), nil)
want("a load going on", S(false, true, false, false), nil)
want("just come: its animation still runs", T({ t = 100, open = true }, 100.3, false), "wait")
want("a moment later", T({ t = 100, open = true }, 101, false), "apply")
want("open here already", T({ t = 100, open = true }, 101, true), "done")
want("to be shut", T({ t = 100, open = false }, 101, true), "apply")
want("not out here", T({ t = 100, open = true }, 101, nil), "wait")
want("not out here for ages", T({ t = 100, open = true }, 100000, nil), "done")
return #bad == 0 and "PASS all" or ("FAIL " .. table.concat(bad, "; "))
