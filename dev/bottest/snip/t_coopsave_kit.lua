-- t_coopsave_kit.lua (dev test, in play): Lei, weapons and upgrades of a co-op save kept apart from the player's own game's
-- (coop8_kit.lua with coop8_coopsave_kit). The live bag's Lei is used; a load is made up (a new player object, as the kit sees
-- one). Files, Lei and state are put back.
if not coop8_coopsave_kit or not coop8_kit_on_coop_save then return "FAIL the co-op saves' own record missing" end
TCK = { run = (TCK and TCK.run or 0) + 1 }
local T = TCK
local out, bad = {}, 0
local function check(what, got, want)
    local ok = got == want
    if not ok then bad = bad + 1 end
    out[#out + 1] = (ok and "ok   " or "BAD  ") .. what .. ": " .. tostring(got) .. (ok and "" or " (wanted " .. tostring(want) .. ")")
end
local C, K, W = coop8_coopsave, coop8_kit, coop8_hostworld
local im = sdk.get_managed_singleton("app.InventoryManager")
local function inv() return im:call("get_activeInventory") end
local function money() return inv():call("getMoney") end
local function set(n) inv():call("setMoney", n) end
local OWN, S5, S6, S7 = coop8_kit_own_file(), "coop8_kit_slot5.txt", "coop8_kit_slot6.txt", "coop8_kit_slot7.txt"
local files = { [OWN] = fs.read(OWN), [S5] = fs.read(S5), [S6] = fs.read(S6), [S7] = fs.read(S7), ["coop8_coopsave_now.txt"] = fs.read("coop8_coopsave_now.txt") }
local was = { coop = C.coop, host = C.host, slot = C.slot, alone = C.alone, list = C.list, money = money(), borrowed = W.borrowed }
local name = coop8_kit_state().inv
local function rec_money(f) local r = coop8_kit_parse(fs.read(f) or "") return r and r[name] and r[name].money or nil end
local function put_file(f, n)                     -- the file as it is for the weapons we have, with this Lei
    local r = coop8_kit_parse(files[OWN] or "") or {}
    r[name] = { money = n, weapons = r[name] and r[name].weapons or {} }
    fs.write(f, coop8_kit_serialize(r))
end
local function load(where)                        -- a load we chose: the save's own Lei is 50, then the new player
    coop8_kit_on_jump("load")
    where()
    set(50)
    K.player = nil
end
local function state(coop, slot) C.coop, C.host, C.slot, C.alone = coop, coop and "h1" or nil, slot, coop and slot ~= nil or nil end
local SET, FOLLOW = 3.5, 3.0
local steps = {
    { function() put_file(S7, 5000) load(function() state(false) end) end, SET, function() end },
    { function() set(1000) end, FOLLOW, function() check("our own game: its file follows", rec_money(OWN), 1000) check("  slot 7's doesn't", rec_money(S7), 5000) end },
    { function() load(function() state(true, 7) end) end, SET, function() check("into slot 7: its Lei", money(), 5000) check("  our own file", rec_money(OWN), 1000) end },
    { function() set(5200) end, FOLLOW, function() check("earned there: slot 7's file", rec_money(S7), 5200) check("  our own file", rec_money(OWN), 1000) end },
    { function() state(false) end, FOLLOW, function() check("a load has begun, the old bag still there: our own file", rec_money(OWN), 1000) check("  slot 7's", rec_money(S7), 5200) end },
    { function() load(function() state(false) end) end, SET, function() check("back in our own game", money(), 1000) end },
    { function() load(function() state(true, nil) end) end, SET, function() check("the host's world, no co-op save: our own Lei comes along", money(), 1000) end },
    { function() set(1500) end, FOLLOW, function() check("  earned there: our own file stays", rec_money(OWN), 1000) check("  slot 7's too", rec_money(S7), 5200) end },
    { function() put_file(S5, 9) state(true, 5) coop8_kit_on_coop_save(5) end, FOLLOW, function()
        check("the first save at a typewriter: the bag as it is", money(), 1500) check("  slot 5's file starts from it", rec_money(S5), 1500) check("  our own file", rec_money(OWN), 1000) end },
    { function() set(1600) end, FOLLOW, function() check("  and follows", rec_money(S5), 1600) end },
    { function() fs.write(S6, "") load(function() state(true, 6) end) end, SET, function() check("a co-op save without a file: the save's own Lei", money(), 50) end },
    { function() load(function() state(true, nil) C.alone = true end) end, SET, function() check("a save in doubt: its own Lei", money(), 50) end },
    { function() set(60) end, FOLLOW, function() check("  in nobody's record", tostring(rec_money(OWN)) .. " " .. tostring(rec_money(S5)), "1000 1600") end },
    { function() K.reset = nil load(function() state(false) end) end, SET, function() check("our own game again", money(), 1000) end },
}
local function finish()
    for f, t in pairs(files) do pcall(fs.write, f, t) end
    for _, f in ipairs({ S5, S6, S7 }) do if not files[f] then pcall(fs.write, f, "") end end
    if not files["coop8_coopsave_now.txt"] then pcall(fs.write, "coop8_coopsave_now.txt", "own\n") end
    C.coop, C.host, C.slot, C.alone, C.list = was.coop, was.host, was.slot, was.alone, was.list
    pcall(set, was.money)
    K.rec, K.src, K.player, K.wanted = nil, nil, nil, false
    local text = (bad == 0 and "PASS " or "FAIL ") .. (#out - bad) .. "/" .. #out
    for _, l in ipairs(out) do if l:sub(1, 3) == "BAD" then text = text .. " | " .. l end end
    T.result = text
end
local k, t, phase, todo = 1, os.clock(), "set", nil
re.on_frame(function()
    if TCK ~= T or T.result then return end
    local ok, e = pcall(function()
        local s, now = steps[k], os.clock()
        if not s then finish() return end
        if phase == "set" then s[1]() t, phase = now, "wait"
        elseif now - t >= s[2] then s[3]() k, phase = k + 1, "set" end
    end)
    if not ok then bad = bad + 1 out[#out + 1] = "BAD  error at step " .. k .. ": " .. tostring(e) finish() end
end)
return "running"
