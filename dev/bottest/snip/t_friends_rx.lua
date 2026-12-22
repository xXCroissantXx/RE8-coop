-- t_friends_rx.lua (bot test, 2026-12-22, parties of up to 4): friends 2 and 3 beside the real friend 1. Bot in play,
-- the other bot linked. The receive file as the game reads it gets friends 2 and 3 added ("@P 2 <id>", "@S2" and their
-- samples: standing 2 m to either side of our player); answers "running", then TFR.result:
--   each friend's place is their own, friend 1's untouched; each gets a body of their own where their samples are;
--   "@2 look rose" dresses friend 2 only; a line of friend 2's that not every script takes yet reaches no handler, the
--   same line from friend 1 does; a handler that fails leaves friend 1 the current one;
--   another player in slot 2 (another id): the old one's samples are let go at once, though the new one's clock is behind;
--   a friend no longer listed: their body goes and nothing of them stays. Friend 1's body is the same object all along.
if type(coop8_use) ~= "function" or type(coop8_ev_dispatch) ~= "function" then return "FAIL coop8_use missing" end
local pm = sdk.get_managed_singleton("app.PropsManager")
local pl = pm and pm:get_field("<Player>k__BackingField")
if not pl or not coop8_friend_pos(os.clock()) then return "SKIP: not in play with a friend" end
if TFR and TFR.undo then pcall(TFR.undo) end
TFR = { t0 = os.clock(), bad = {}, n = 0, step = 1, seq = 0, ids = { [2] = "9002", [3] = "9003" }, clock = { [2] = 500, [3] = 90000 } }
local T = TFR
T.gunpath = "Character/It/it02/000/it02_000_Handgun_01"
local function w(what, ok, info) T.n = T.n + 1 if not ok then T.bad[#T.bad + 1] = what .. (info ~= nil and (": " .. tostring(info)) or "") end end
local function me() return pl:call("get_Transform"):call("get_Position") end
local function on(k, f) local was = coop8_use(k) local r = { pcall(f) } coop8_use(was) if r[1] then return r[2], r[3], r[4] end end
T.id1 = coop8_slot_ids[1] or "9001"            -- (another id there is another player: their body would go)
local read = coop8_link_read
T.hear = {}
coop8_event_handlers[#coop8_event_handlers + 1] = function(text, from)
    if TFR ~= T or T.result then return end
    if text:match("^tfr") or text:match("^ekill tfr") then T.hear[#T.hear + 1] = text .. "|" .. tostring(from) .. "|" .. coop8_slot end
    if text:match("^look tfr") then error("a handler that fails") end
end
local rows = { [2] = {}, [3] = {} }
coop8_link_read = function()
    local text = read()
    if text == nil then return text end
    T.seq = T.seq + 1
    local m, out = me(), {}
    local head, rest = text:match("^(@R %d+\n)(.*)$")
    if not head then return text end
    rest = rest:gsub("@P %d %S+\n", "")
    out[#out + 1] = head .. "@P 0 -\n@P 1 " .. T.id1 .. "\n"
    for k = 2, 3 do if T.ids[k] then out[#out + 1] = "@P " .. k .. " " .. T.ids[k] .. "\n" end end
    for k = 2, 3 do
        if T.ids[k] then
            local r = rows[k]
            r[#r + 1] = string.format("%d %.4f %.4f %.4f %.4f 0 0 0 1 4 1 0 0 0", T.seq + (T.seq0 or 0), T.clock[k] + os.clock() - T.t0,
                m.x + (k == 2 and 2 or -2), m.y, m.z)
            while #r > 32 do table.remove(r, 1) end
            out[#out + 1] = "@S" .. k .. "\n" .. table.concat(r, "\n") .. "\n"
        end
    end
    return table.concat(out) .. rest
end
T.undo = function() coop8_link_read = read end
local function where(k) local s = coop8_friend_pos(os.clock(), k) if not s then return nil end local m = me() return s.px - m.x end
local function near(a, b, e) return a ~= nil and b ~= nil and math.abs(a - b) <= (e or 0.6) end
local root1 = coop8_ghost_body()
T.at1 = coop8_friend_pos(os.clock()).px
local steps = {
    { "their places", 5, function() return where(2) and where(3) end, function()
        w("friend 2's place", near(where(2), 2), where(2)) w("friend 3's place", near(where(3), -2), where(3))
        w("friend 1 still there", coop8_friend_pos(os.clock(), 1) ~= nil and coop8_friend_pos(os.clock()) == coop8_friend_pos(os.clock(), 1))
        w("friend 1 is the current one", coop8_slot == 1, coop8_slot)
        coop8_ev_dispatch("@2 look rose") coop8_ev_dispatch("@3 look heisenberg") end },
    { "their bodies", 25, function()
        local a, b = on(2, coop8_ghost_look_state), on(3, coop8_ghost_look_state)
        return a and b and a.dressed and b.dressed and on(2, function() return coop8_ghost_body_state().state end) == "ready"
            and on(3, function() return coop8_ghost_body_state().state end) == "ready" end,
      function()
        local r2, r3 = on(2, coop8_ghost_body), on(3, coop8_ghost_body)
        w("a body each", r2 ~= nil and r3 ~= nil and r2 ~= r3 and r2:get_address() ~= (coop8_ghost_body() and coop8_ghost_body():get_address()))
        local a, b = on(2, coop8_ghost_look_state), on(3, coop8_ghost_look_state)
        w("friend 2 is Rose", a and a.built_as == "rose", a and a.built_as)
        w("friend 3 is Heisenberg", b and b.built_as == "heisenberg", b and b.built_as)
        -- a gun, health and a fall of their own
        T.gun1 = coop8_weapons.F and coop8_weapons.F.go
        coop8_ev_dispatch("@2 wequip ri3046_Inventory " .. (coop8_weapons.F.info and coop8_weapons.F.info.path or T.gunpath) .. " R_Wep 0 0 0 0 0 0 1")
        coop8_ev_dispatch("@2 wpose 2000 100")
        T.hp1, T.down1 = coop8_revive.friend_hp, coop8_revive.friend_down
        coop8_ev_dispatch("@2 hp 0.25") coop8_ev_dispatch("@3 down")
        w("friend 1's health and state untouched", coop8_revive.friend_hp == T.hp1 and coop8_revive.friend_down == T.down1, tostring(coop8_revive.friend_hp) .. " " .. tostring(coop8_revive.friend_down))
        w("friend 2's health", on(2, function() return coop8_revive.friend_hp end) == 0.25)
        w("friend 3 is down", on(3, function() return coop8_revive.friend_down end) == true)
        w("friend 1's character isn't theirs", coop8_ghost_friend_look() ~= "heisenberg" or T.look1 == "heisenberg", coop8_ghost_friend_look())
        T.wait_t = os.clock() end },
    { "drawn where their samples are", (TFR_HOLD or 1) + 2, function() return os.clock() - T.wait_t > (TFR_HOLD or 1.0) end, function()
        local m = me()
        for k, dx in pairs({ [2] = 2, [3] = -2 }) do
            local p = on(k, function() return coop8_ghost_body():call("get_Transform"):call("get_Position") end)
            w("friend " .. k .. "'s body in place", p ~= nil and near(p.x - m.x, dx, 0.3), p and p.x - m.x)
        end
        local g2 = on(2, function() return coop8_weapons.F.go end)
        w("friend 2 has a gun of their own", g2 ~= nil and (T.gun1 == nil or g2:get_address() ~= T.gun1:get_address()))
        w("friend 1's gun is the one it was", coop8_weapons.F.go == T.gun1 or (T.gun1 ~= nil and coop8_weapons.F.go ~= nil and coop8_weapons.F.go:get_address() == T.gun1:get_address()))
        if g2 then
            local p = g2:call("get_Transform"):call("get_Position")
            w("friend 2's gun is at them", near(p.x - m.x, 2, 1.0), p.x - m.x)
        end
        coop8_ev_dispatch("@3 up")
        w("friend 1's body is the one it was", root1 == nil or (coop8_ghost_body() ~= nil and coop8_ghost_body():get_address() == root1:get_address()))
        coop8_ev_dispatch("@2 tfr 1") coop8_ev_dispatch("tfr 2") coop8_ev_dispatch("@2 look tfr")
        w("not taken from friend 2, taken from friend 1", table.concat(T.hear, ",") == "tfr 2|1|1", table.concat(T.hear, ","))
        w("after a handler that failed", coop8_slot == 1, coop8_slot)
        T.ids[2], T.clock[2], T.seq0, rows[2] = "9222", 3, -T.seq, {} end },      -- another player, a younger clock and count
    { "another in slot 2", 3, function() local s = coop8_friend_pos(os.clock(), 2) return s ~= nil and s.t < 100 end, function()
        w("the newcomer's samples", near(where(2), 2), where(2))
        w("the newcomer isn't the one before", on(2, coop8_ghost_friend_look) == "ethan", on(2, coop8_ghost_friend_look))
        T.root3 = on(3, coop8_ghost_body)
        T.ids[3] = nil end },
    { "friend 3 left", 3, function() return coop8_slots_on[3] == nil end, function()
        w("their place", coop8_friend_pos(os.clock(), 3) == nil)
        T.ids[2] = nil end },
    { "all gone", 4, function() return coop8_slots_on[2] == nil end, function()
        w("friend 3's body gone", T.root3 == nil or not coop8_alive(T.root3))
        w("friend 1 stays", coop8_friend_pos(os.clock()) ~= nil)
        w("friend 1's body is still the one it was", root1 == nil or (coop8_ghost_body() ~= nil and coop8_ghost_body():get_address() == root1:get_address())) end },
}
T.look1 = coop8_ghost_friend_look()
re.on_frame(function()
    if TFR ~= T or T.result then return end
    local s = steps[T.step]
    if not s then
        T.undo()
        T.result = #T.bad == 0 and ("TFR PASS " .. T.n) or ("FAIL " .. table.concat(T.bad, "; "))
        return
    end
    T.s_t0 = T.s_t0 or os.clock()
    local ok, r = pcall(s[3])
    if not ok or (not r and os.clock() - T.s_t0 > s[2]) then w(s[1] .. (ok and (" (not in " .. s[2] .. " s)") or ""), false, r) T.step = #steps + 1 return end
    if r then local ok2, e = pcall(s[4]) if not ok2 then w(s[1], false, e) end T.step, T.s_t0 = T.step + 1, nil end
end)
return "running"
