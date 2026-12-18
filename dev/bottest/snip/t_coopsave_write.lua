-- t_coopsave_write.lua (dev test): which saves get past coop8_coopsave.lua, with the game's own StartSaveAuto. NOTHING IS WRITTEN:
-- needs the bots' save guard (dev/coop8_saveguard.lua) and adds a block of its own. The stamps are stood in for.
if not (coop8_coopsave_to_slot and coop8_coopsave_may_write and coop8_coopsave_wrote) then return "FAIL coop8_coopsave's writing missing" end
local guard = fs.read("coop8_nosave.txt")
if not guard or guard == "" then return "FAIL no save guard here: not run" end
TCW = { run = (TCW and TCW.run or 0) + 1 }
local T, RUN = TCW, TCW.run
if not TCW_HOOKED then
    TCW_HOOKED = true
    sdk.hook(sdk.find_type_definition("app.SaveLoadManager"):get_method("SaveViaStart"), function(args)
        pcall(function() TCW_SLOT = sdk.to_managed_object(args[3]):get_field("SlotNo") end)
        return sdk.PreHookResult.SKIP_ORIGINAL
    end, function(r) return r end)
end
local C, W = coop8_coopsave, coop8_hostworld
local out, bad = {}, 0
local function check(what, got, want)
    local ok = got == want
    if not ok then bad = bad + 1 end
    out[#out + 1] = (ok and "ok   " or "BAD  ") .. what .. ": " .. tostring(got) .. (ok and "" or " (wanted " .. tostring(want) .. ")")
end
local was = { coop = C.coop, host = C.host, slot = C.slot, alone = C.alone, list = C.list }
local now_file, list_file = fs.read("coop8_coopsave_now.txt"), fs.read("coop8_coopsaves.txt")
local copy_file = fs.read("coop8_coopsaves_backup.txt")          -- (the list's copy, written with it: put back too)
local stamps_f, say_f, host_f = coop8_coopsave_stamps, coop8_join_say, W.host
local said, stamps = {}, nil
coop8_join_say = function(t) said[#said + 1] = t end
coop8_coopsave_stamps = function() return stamps end
W.host = "Bob"
local function finish()
    coop8_coopsave_stamps, coop8_join_say, W.host = stamps_f, say_f, host_f
    C.coop, C.host, C.slot, C.alone, C.list, C.pending, C.said_behind = was.coop, was.host, was.slot, was.alone, was.list, nil, nil
    pcall(fs.write, "coop8_coopsave_now.txt", now_file or "own\n")
    pcall(fs.write, "coop8_coopsaves.txt", list_file or "coopsaves 1\n")
    pcall(fs.write, "coop8_coopsaves_backup.txt", copy_file or "")
    local text = (bad == 0 and "PASS " or "FAIL ") .. (#out - bad) .. "/" .. #out
    for _, l in ipairs(out) do if l:sub(1, 3) == "BAD" then text = text .. " | " .. l end end
    T.result = text
end
local ch, step = coop8_coopsave_point()
if not ch then finish() return "FAIL no chapter: " .. T.result end
-- The story flows read empty for a frame now and then (12 of 17612 frames, bot B 2026-12-16): the place must not flicker.
do
    local flows_f, story_f = coop8_story_flows, coop8_check_story
    local function point_with(empty, story)
        local n = 0
        coop8_story_flows = function() n = n + 1 if empty[n] then return {} end return flows_f() end
        coop8_check_story = story or story_f
        local ok, a, b = pcall(coop8_coopsave_point)
        coop8_story_flows, coop8_check_story = flows_f, story_f
        return ok and tostring(a) .. " " .. tostring(b) or "error " .. tostring(a)
    end
    local here = ch .. " " .. step
    check("the flows read empty once, then well", point_with({ true }), here)
    check("  well, then empty", point_with({ false, true }), here)
    check("the game's progress list can't be read: not known, no step 0", point_with({}, function() return {} end), "nil nil")
end
local function E(host, s) return { host = host, stamp = 50, chapter = ch, step = s or step } end
local USED = { [0] = 70, [3] = 40, [7] = 50 }
local function last_said() return said[#said] end
local function result() return tostring(TCW_SLOT) .. " " .. (C.last and (C.last.ok and "write" or C.last.why) or "nothing") end
local steps = {
    { function() C.list = {} stamps = USED coop8_coopsave_enter("h1", nil, false) end, nil,
      function() check("no co-op save yet: a checkpoint", result(), "0 none") check("  nothing said", #said, 0) end },
    { function() C.list = { [7] = E("h1") } coop8_coopsave_enter("h1", nil, false) end, nil,
      function() check("a checkpoint goes to the co-op save", result(), "7 write") end },
    { function() C.list = { [7] = E("h1") } coop8_coopsave_enter("h1", nil, false) end, nil, function()
          check("on arrival, a co-op save", coop8_coopsave_arrival(), "Checkpoints save in slot 7.")
          C.slot = nil check("on arrival, none", coop8_coopsave_arrival(), "Save at a typewriter to keep your progress.")
          C.list = { [7] = E("h1", step + 100) } coop8_coopsave_enter("h1", nil, false)
          check("on arrival, the host behind", coop8_coopsave_arrival(), "This world is behind your co-op save: checkpoints aren't saved. A typewriter still saves.")
          C.said_behind = nil said = {} end },
    { function() C.list = { [7] = E("h1", step + 100) } coop8_coopsave_enter("h1", nil, false) end, nil,
      function() check("the host is behind", result(), "7 behind")
          check("  said", last_said(), "Bob's world is behind your co-op save: checkpoints aren't saved. A typewriter still saves.") said = {} end },
    { function() end, nil, function() check("  a second time", result(), "7 behind") check("  said once", #said, 0) end },
    { function() end, 7, function() check("  the player's own save over it", result(), "7 write") end },
    { function() C.list = { [7] = E("h1") } coop8_coopsave_enter("h1", nil, false) end, 3,
      function() check("a save of their own", result(), "3 own") check("  said", last_said(), "Slot 3 is your own save. Pick an empty slot.") end },
    { function() C.list = { [7] = E("h2") } coop8_coopsave_enter("h1", nil, false) end, 7,
      function() check("another host's", result(), "7 host") end },
    { function() stamps = nil C.slot = 7 end, nil, function() check("the slots can't be read", result(), "7 unknown") stamps = USED end },
    { function() C.list = { [7] = E("h1") } coop8_coopsave_enter("h1", nil, false) C.pending = { slot = 7, before = 50, t = os.clock(), host = "h1", chapter = ch, step = step }
          coop8_coopsave_leave("test") end, 7, function() check("the own game over a slot just saved", result(), "7 write") check("  noted", C.pending and C.pending.own, true) stamps = { [0] = 70, [3] = 40, [7] = 51 } end },
    { 2.0, function() check("  off the list, once it's written", C.list[7], nil) check("  nothing on its way", C.pending, nil) stamps = USED
              check("  in the file too", coop8_coopsave_parse(fs.read("coop8_coopsaves.txt"))[7], nil) end },
    { function() end, nil, function() check("the own game", result(), "0 write") check("  not listed", C.pending, nil) end },
    { function() end, 3, function() check("the own game, slot 3", result(), "3 write") end },
    { function() C.list = {} said = {} coop8_coopsave_enter("h1", nil, false) end, 5,
      function() check("an empty slot", result(), "5 write") check("  noted in a file before the disk", (fs.read("coop8_coopsave_pending.txt") or ""):match("^pending slot 5 before %- time %d+ auto 0 ") ~= nil, true) check("  not listed yet", C.list[5], nil) check("  nothing said yet", #said, 0)
          stamps = { [0] = 70, [3] = 40, [5] = 90, [7] = 50 } end },
    { 2.0, function()
          check("written: listed", C.list[5] and C.list[5].stamp, 90) check("  whose", C.list[5] and C.list[5].host, "h1")
          check("  where", C.list[5] and (C.list[5].chapter .. " " .. C.list[5].step), ch .. " " .. step)
          check("  checkpoints go there now", C.slot, 5) check("  in the file", (coop8_coopsave_parse(fs.read("coop8_coopsaves.txt"))[5] or {}).stamp, 90)
          check("  said", last_said(), "Co-op progress saved in slot 5. Checkpoints save there too.") said = {} end },
    { function() end, nil, function() check("the next checkpoint", result(), "5 write") stamps[5] = 95 end },
    { 2.0, function() check("  its stamp kept up", C.list[5] and C.list[5].stamp, 95) check("  nothing said", #said, 0) end },
    { function() end, 8, function() check("another empty slot", result(), "8 write") end },
    { 12.0, function() check("the write didn't happen: not listed", C.list[8], nil) check("  the old one stays", C.slot, 5) check("  told", last_said(), "Slot 8 wasn't saved.") check("  the note is gone", fs.read("coop8_coopsave_pending.txt"), "") end },
}
local k, t, phase = 1, os.clock(), "set"
local ask
if not TCW_ENTRY then
    TCW_ENTRY = true
    re.on_application_entry("UpdateBehavior", function()
        local a = TCW_ASK
        if not a then return end
        TCW_ASK = nil
        local h = sdk.find_type_definition("app.SaveLoadHelper")
        local ok, e = pcall(function()
            if a == "auto" then h:get_method("StartSaveAuto(System.Object)"):call(nil, nil)
            else h:get_method("StartSaveAuto(System.Object, System.Int32, System.Boolean)"):call(nil, nil, a, false) end
        end)
        if not ok then log.info("[t_coopsave_write] " .. tostring(e)) end
    end)
end
re.on_frame(function()
    if TCW ~= T or T.run ~= RUN or T.result then return end
    local ok, e = pcall(function()
        local s, now = steps[k], os.clock()
        if not s then finish() return end
        if type(s[1]) == "number" then
            if now - t >= s[1] then s[2]() k, t = k + 1, now end
            return
        end
        if phase == "set" then
            s[1]()
            TCW_SLOT, C.last = nil, nil
            TCW_ASK = s[2] or "auto"
            phase, t = "wait", now
        elseif TCW_SLOT ~= nil and C.last and now - t > 0.3 or now - t > 4 then
            s[3]()
            k, t, phase = k + 1, now, "set"
        end
    end)
    if not ok then bad = bad + 1 out[#out + 1] = "BAD  error at step " .. k .. ": " .. tostring(e) finish() end
end)
return "running"
