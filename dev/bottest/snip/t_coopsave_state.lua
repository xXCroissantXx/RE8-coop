-- t_coopsave_state.lua (dev test): "we're in a co-op save" (coop8_coopsave.lua), kept over a reset of the scripts. The slots'
-- time stamps, the files and the session are stood in for; everything is put back.
if not (coop8_coopsave_restore_pending and coop8_coopsave_landed and coop8_coopsave_enter and coop8_coopsave_leave and coop8_coopsave_restore and coop8_coopsave_loaded) then return "FAIL coop8_coopsave's state missing" end
local out, bad = {}, 0
local function check(what, got, want)
    local ok = got == want
    if not ok then bad = bad + 1 end
    out[#out + 1] = (ok and "ok   " or "BAD  ") .. what .. ": " .. tostring(got) .. (ok and "" or " (wanted " .. tostring(want) .. ")")
end
local C = coop8_coopsave
local NOW, LIST = "coop8_coopsave_now.txt", "coop8_coopsaves.txt"
local was = { coop = C.coop, host = C.host, slot = C.slot, alone = C.alone, list = C.list }
local now_file, list_file, pend_file = fs.read(NOW), fs.read(LIST), fs.read("coop8_coopsave_pending.txt")
local copy_file = fs.read("coop8_coopsaves_backup.txt")          -- (the list's copy, written with it: put back too)
local stamps_f, fake = coop8_coopsave_stamps, coop8_session_fake
local ok, err = pcall(function()
    C.list = { [7] = { host = "h1", stamp = 50, chapter = "Chapter2_2", step = 300 }, [9] = { host = "h2", stamp = 60, chapter = "Chapter2_2", step = 10 } }
    coop8_coopsave_stamps = function() return { [0] = 70, [3] = 40, [7] = 50, [9] = 60 } end
    coop8_coopsave_enter("h1", 7, true)
    check("in a co-op save", tostring(C.coop) .. " " .. tostring(C.slot) .. " " .. tostring(C.alone), "true 7 true")
    check("  the file says so", (fs.read(NOW) or ""):match("^[^\r\n]*"), "coop 7 1 h1")
    C.coop, C.host, C.slot, C.alone = false, nil, nil, nil            -- "Reset scripts": a new Lua state, only the file is left
    coop8_coopsave_restore()
    check("after a reset", tostring(C.coop) .. " " .. tostring(C.slot) .. " " .. tostring(C.alone) .. " " .. tostring(C.host), "true 7 true h1")
    coop8_coopsave_enter("h1", nil, false)
    check("the host's world: their co-op save", tostring(C.slot) .. " " .. tostring(C.alone), "7 false")
    coop8_coopsave_enter("h3", nil, false)
    check("a host with none yet", tostring(C.coop) .. " " .. tostring(C.slot), "true nil")
    check("  the file", (fs.read(NOW) or ""):match("^[^\r\n]*"), "coop - 0 h3")
    C.coop, C.host = false, nil
    coop8_coopsave_restore()
    check("  after a reset", tostring(C.coop) .. " " .. tostring(C.slot) .. " " .. tostring(C.host), "true nil h3")
    coop8_coopsave_enter(nil, nil, false)
    C.coop = false
    coop8_coopsave_restore()
    check("host unknown, after a reset: still co-op", tostring(C.coop) .. " " .. tostring(C.host), "true nil")
    coop8_coopsave_leave("test")
    check("left", tostring(C.coop) .. " " .. tostring(C.slot), "false nil")
    check("  the file", (fs.read(NOW) or ""):match("^[^\r\n]*"), "own")
    coop8_coopsave_restore()
    check("  after a reset", C.coop, false)
    -- which slot was loaded
    coop8_coopsave_loaded(7)
    check("slot 7 loaded", tostring(C.coop) .. " " .. tostring(C.slot) .. " " .. tostring(C.alone) .. " " .. tostring(C.host), "true 7 true h1")
    coop8_coopsave_loaded(3)
    check("an own slot loaded", C.coop, false)
    coop8_coopsave_loaded(-1)
    check("the newest (-1), an autosave of the own", C.coop, false)
    coop8_coopsave_stamps = function() return { [0] = 10, [7] = 50 } end
    coop8_coopsave_loaded(-1)
    check("the newest (-1), the co-op save", tostring(C.coop) .. " " .. tostring(C.slot), "true 7")
    coop8_coopsave_stamps = function() return { [0] = 10, [7] = 51 } end
    coop8_coopsave_loaded(7)
    -- (our own game saved over it takes it off the list: still there with another stamp = saved somewhere we didn't see)
    check("listed, with another stamp: in doubt, co-op without a slot", tostring(C.coop) .. " " .. tostring(C.slot) .. " " .. tostring(C.alone) .. " " .. tostring(C.host), "true nil true h1")
    check("  told once in play", tostring(coop8_coopsave_landed()), "Slot 7 was saved since by a game without this PC's co-op list. Checkpoints aren't saved: save at a typewriter, in an empty slot.")
    coop8_coopsave_stamps = function() return { [0] = 10, [7] = 50 } end
    coop8_coopsave_loaded(7)
    check("a co-op save loaded: told in play", tostring(coop8_coopsave_landed()), "You're in your co-op save (slot 7). Checkpoints save there.")
    coop8_coopsave_loaded(0)
    check("an own one: nothing to tell", coop8_coopsave_landed(), nil)
    coop8_coopsave_stamps = function() return nil end
    coop8_coopsave_loaded(7)
    check("stamps unknown, a slot on the list: co-op to be safe", tostring(C.coop) .. " " .. tostring(C.slot), "true 7")
    coop8_coopsave_enter("h1", nil, false)
    check("stamps unknown: no slot to write to", C.slot, nil)
    -- audit 2026-12-18: the game doesn't say which slot, and there are co-op saves: nothing is saved till the next load says
    local L0 = C.list
    coop8_coopsave_loaded(-1)
    check("stamps unknown, no slot named (-1), co-op saves listed: in doubt", tostring(C.coop) .. " " .. tostring(C.slot) .. " " .. tostring(C.host) .. " " .. tostring(C.alone), "true nil nil true")
    check("  told in play", tostring(coop8_coopsave_landed()), "The mod couldn't tell which save this is. Nothing is saved until you load a save again.")
    check("  no checkpoint", select(2, coop8_coopsave_gate({ coop = C.coop, slot = 0, host = C.host })), "none")
    check("  no typewriter save in an empty slot", select(2, coop8_coopsave_gate({ coop = C.coop, slot = 5, used = false, host = C.host })), "unknown")
    check("  nor over a save of our own", select(2, coop8_coopsave_gate({ coop = C.coop, slot = 3, used = true, host = C.host })), "own")
    check("  whose things: nobody's record", coop8_coopsave_kit(), "none")
    check("  the file says so", (fs.read(NOW) or ""):match("^[^\r\n]*"), "coop - 1 -")
    coop8_coopsave_loaded(nil)
    check("no slot at all: in doubt too", tostring(C.coop) .. " " .. tostring(C.host), "true nil")
    coop8_coopsave_loaded(3)
    check("the next load names an own slot: our own game again", C.coop, false)
    C.list = {}
    coop8_coopsave_loaded(nil)
    check("no slot, no co-op save on the list: our own game", C.coop, false)
    C.list = L0
    coop8_coopsave_enter("h1", nil, false)
    -- the game died between a write and its listing (or "Reset scripts" then)
    local TICKS = 621355968000000000
    local function at(t) return TICKS + t * 10000000 end
    local function pending(t, before) fs.write("coop8_coopsave_pending.txt", string.format("pending slot 7 before %s time %d auto 1 step 300 chapter Chapter2_2 host h1\n", before, t)) C.pending = nil coop8_coopsave_restore_pending() end
    local T0 = os.time()
    C.list = { [7] = { host = "h1", stamp = 50, chapter = "Chapter2_1", step = 5 } }
    coop8_coopsave_stamps = function() return { [0] = 10, [7] = at(T0 - 100000 + 3) } end
    pending(T0 - 100000, "50")
    coop8_coopsave_loaded(7)
    check("written, the game died before the list: listed at the next load", tostring(C.coop) .. " " .. tostring(C.slot) .. " " .. C.list[7].chapter .. " " .. C.list[7].step, "true 7 Chapter2_2 300")
    check("  the note is gone", (fs.read("coop8_coopsave_pending.txt") or ""), "")
    C.list = {}
    pending(T0 - 100000, "-")
    coop8_coopsave_loaded(7)
    check("  a first save too", tostring(C.coop) .. " " .. tostring(C.slot), "true 7")
    C.list = {}
    coop8_coopsave_stamps = function() return { [0] = 10, [7] = at(T0 - 50000) } end
    pending(T0 - 100000, "-")
    coop8_coopsave_loaded(7)
    check("saved hours after it: not that write", tostring(C.coop) .. " " .. tostring(C.list[7]), "false nil")
    C.list = { [7] = { host = "h1", stamp = 50, chapter = "Chapter2_1", step = 5 } }
    coop8_coopsave_stamps = function() return { [0] = 10, [7] = 50 } end
    pending(T0 - 100000, "50")
    coop8_coopsave_loaded(7)
    check("never written: as before", C.list[7].chapter .. " " .. tostring(C.slot), "Chapter2_1 7")
    fs.write("coop8_coopsave_pending.txt", "")
    C.pending = nil
    -- whose world
    coop8_session_fake = { state = "joined", owner = "123", peer = "9" }
    check("the session's host", coop8_coopsave_host(), "123")
    coop8_session_fake = { state = "none", owner = "-" }
    check("no session: CoopNet's friend", coop8_coopsave_host("state=running\npeer=steam:456\n"), "456")
    check("  on this PC", coop8_coopsave_host("state=running\r\npeer=127.0.0.1:27973\r\n"), "127.0.0.1:27973")
    check("  nobody", coop8_coopsave_host("state=running\npeer=steam:0\n"), nil)
    check("  nothing there", coop8_coopsave_host("peer=-\n"), nil)
end)
coop8_coopsave_stamps, coop8_session_fake = stamps_f, fake
C.coop, C.host, C.slot, C.alone, C.list = was.coop, was.host, was.slot, was.alone, was.list
pcall(fs.write, NOW, now_file or "own\n")
pcall(fs.write, LIST, list_file or "coopsaves 1\n")
pcall(fs.write, "coop8_coopsaves_backup.txt", copy_file or "")
C.pending, C.told = nil, nil
pcall(fs.write, "coop8_coopsave_pending.txt", pend_file or "")
if not ok then bad = bad + 1 out[#out + 1] = "BAD  error: " .. tostring(err) end
local st = coop8_coopsave_stamps()
check("the real slots can be read", st ~= nil and st[0] ~= nil, true)
local text = (bad == 0 and "PASS " or "FAIL ") .. (#out - bad) .. "/" .. #out
for _, l in ipairs(out) do if l:sub(1, 3) == "BAD" then text = text .. " | " .. l end end
return text
