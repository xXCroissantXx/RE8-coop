-- _babyline.lua (dev only): one short line: our player (place, hidden, down, health), the friend as we know them, the baby
local o = {} local function s(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
local p = B.player():call("get_Transform"):call("get_Position") local up, st, hp
for _, c in ipairs(coop8_elements(B.player():call("get_Components"))) do if c:get_type_definition():get_full_name():find("PlayerUpdater") then st = s(c.call, c, "get_playerstatus") end end
local dc = st and s(st.call, st, "get_damageController") hp = dc and (s(dc.call, dc, "get_currentHitPoint") or s(dc.call, dc, "get_CurrentHealth") or s(dc.call, dc, "get_HitPoint"))
o[1] = string.format("me %.1f,%.1f%s%s%s hp%s", p.x, p.z, s(st.call, st, "get_isHideShelf") and " HID" or "", s(st.call, st, "get_isProne") and " prone" or "", coop8_revive.downed and " DOWN" or "", hp and string.format("%.0f", hp) or "?")
local mt = B.player():call("getComponent(System.Type)", sdk.typeof("via.motion.MotionFsm2")) o[2] = tostring(mt and s(mt.call, mt, "getCurrentNodeName", 0))
for id, e in pairs(coop8_enemies.tracked) do if id:find("em1380") then
    local th = s(e.up.call, e.up, "get_think") local m = th and s(th.get_field, th, "Memory") local q = e.go:call("get_Transform"):call("get_Position") local r = m and s(m.get_field, m, "room")
    local au = s(e.up.call, e.up, "get_actionUpdater") local ca = au and s(au.get_field, au, "CurrentAction") local tor = th and s(th.get_field, th, "<thinkOrder>k__BackingField")
    local function f(x, k) return x and s(x.get_field, x, "<" .. k .. ">k__BackingField") == true end
    local g = {} local gu = th and (s(th.get_field, th, "GoalUpdater") or s(th.call, th, "get_goalUpdater")) or nil
    o[#o + 1] = string.format("| %s %.1f,%.1f d%.1f %s %s%s%s%s%s%s ord=%s", coop8_enemies.puppets[id] and "copy" or "RUNS", q.x, q.z, ((p.x - q.x) ^ 2 + (p.z - q.z) ^ 2) ^ 0.5, ca and ca:get_type_definition():get_name() or "-",
        f(m, "hasLostPlayer") and "LOST " or "", f(m, "isInsideRoom") and "INROOM " or "", f(r, "isHidingUnderBed") and "UNDERBED " or "", f(r, "isHidingUnderDesk") and "UNDERDESK " or "", f(r, "isSearching") and "SEARCH " or "", "rs" .. tostring(r and s(r.get_field, r, "<ransackState>k__BackingField")), tor and tostring(s(tor.get_field, tor, "Name")) or "-") end end
return table.concat(o, " ")
