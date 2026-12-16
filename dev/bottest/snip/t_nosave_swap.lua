-- t_nosave_swap.lua (dev test, one bot in play): the host's world for a guest with no save (coop8_hostworld.lua): its play
-- statistics and tutorials emptied, and a world that can't be used told before the jump. On copies read back from this
-- game's own text: nothing live is touched.
if not (coop8_hostworld_fresh and coop8_hostworld_check and coop8_hostworld_load_bare) then return "FAIL coop8_hostworld_fresh missing" end
_G.TNW = { result = nil }
local W = coop8_hostworld
local was = { text = W.text, arm_t = W.arm_t, bare = W.bare, mine = W.mine }
local function go()
    local bad, n = {}, 0
    local function check(what, got, want) n = n + 1 if got ~= want then bad[#bad + 1] = what .. ": " .. tostring(got) end end
    local secs, list = coop8_hostworld_snapshot()
    local lines = coop8_hostworld_write(secs)
    local text = "coop8world 1 " .. #secs .. " " .. #lines .. "\n" .. table.concat(lines, "\n")
    list:call("Clear")
    local rec = {}
    for _, s in ipairs((coop8_hostworld_read(lines))) do rec[s:get_type_definition():get_full_name()] = s end
    local function count(o, f) return o:get_field(f):call("get_Count") end
    local G, T, I = rec["app.GameRecordManager.SaveData"], rec["app.TutorialManager.SaveData"], rec["app.InventoryManager.SaveData"]
    local U = G:get_field("PlayUnit")
    for _, f in ipairs({ "CountOfDead", "UsedMoney", "CountOfGameClears", "CountOfCompound" }) do U:set_field(f, 7) end
    check("(there is something to empty)", count(G, "ItemUnits") > 0 and count(T, "datas") > 0 and U:get_field("UsedMoney") == 7, true)
    local hard = U:get_field("Difficulty")
    local bag = table.concat((coop8_hostworld_write({ I })), "\n")
    for _, s in pairs({ G, T, I }) do coop8_hostworld_fresh(s) end
    for _, f in ipairs({ "ItemUnits", "EnemyUnits", "DependDLCUnits", "UnlockWorks" }) do check(f .. " empty", count(G, f), 0) end
    for _, f in ipairs({ "CountOfDead", "UsedMoney", "CountOfGameClears", "CountOfCompound" }) do check(f, U:get_field(f), 0) end
    check("clear times empty", count(U, "FastClearTimes"), 0)
    check("the difficulty stays", U:get_field("Difficulty"), hard)
    check("tutorials empty", count(T, "datas"), 0)
    check("the bag isn't touched", table.concat((coop8_hostworld_write({ I })), "\n") == bag, true)
    G:set_field("UnlockWorks", nil) T:set_field("datas", nil) U:set_field("FastClearTimes", nil)
    check("a list that isn't there is no error", (pcall(function() coop8_hostworld_fresh(G) coop8_hostworld_fresh(T) end)), true)
    G:set_field("PlayUnit", nil)
    check("  nor a missing record", (pcall(coop8_hostworld_fresh, G)), true)
    local function world(t) W.text = t return (coop8_hostworld_check()) end
    check("a whole world", world(text), true)
    check("a cut one", world(text:sub(1, #text // 2)), false)
    check("too few records", world((text:gsub("^coop8world 1 %d+", "coop8world 1 999999"))), false)
    check("one without a story", (function()
        local some = {}
        for _, s in ipairs((coop8_hostworld_read(lines))) do if s:get_type_definition():get_full_name() ~= "app.LevelFlowManager.SaveDataClass" then some[#some + 1] = s end end
        local l = coop8_hostworld_write(some)
        return world("coop8world 1 " .. #some .. " " .. #l .. "\n" .. table.concat(l, "\n"))
    end)(), false)
    check("none here", world(nil), false)
    check("  and no jump then", coop8_hostworld_load_bare(false, false, function() end), false)
    W.arm_t, W.bare, W.mine = os.clock(), true, nil
    check("nothing is put over the host's things", coop8_hostworld_brings(), true)
    W.bare = nil
    check("an ordinary load: our record is", coop8_hostworld_brings(), false)
    return (#bad == 0 and "PASS " or "FAIL ") .. (n - #bad) .. "/" .. n .. (#bad > 0 and " | " .. table.concat(bad, " | ") or "")
end
TNW_GO = function()
    TNW_GO = nil
    local ok, r = pcall(go)
    W.text, W.arm_t, W.bare, W.mine = was.text, was.arm_t, was.bare, was.mine
    TNW.result = ok and r or "FAIL error: " .. tostring(r)
end
if not TNW_HOOKED then
    TNW_HOOKED = true
    re.on_application_entry("UpdateBehavior", function() if TNW_GO then TNW_GO() end end)
end
return "running"
