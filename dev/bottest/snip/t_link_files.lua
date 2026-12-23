-- t_link_files.lua (bot test, 2026-12-22): the two link files are kept open and written in place. Texts are taken whole or not
-- at all, the older files are used when the kept-open ones can't be, and a read or a write costs next to nothing.
local out, n, bad = {}, 0, 0
local function T(name, ok, more) n = n + 1 if not ok then bad = bad + 1 out[#out + 1] = "FAIL " .. name .. (more ~= nil and (" (" .. tostring(more) .. ")") or "") end end
if type(coop8_link_unpack) ~= "function" then return "FAIL coop8_link_unpack missing" end
-- one text out of what the file holds
local U = coop8_link_unpack
T("whole", U("L 3 5\nab\ncd\nE 3\nrest of a longer one") == 3 and select(2, U("L 3 5\nab\ncd\nE 3\nrest")) == "ab\ncd")
T("torn: the end is another's", U("L 4 5\nab\ncd\nE 3\n") == nil)
T("torn: too short", U("L 4 500\nab\ncd\nE 4\n") == nil)
T("not ours", U("") == nil and U("@R 5\n") == nil and U("L x y\n") == nil)
T("empty text", select(2, U("L 1 0\n\nE 1\n")) == "")
-- a file of its own: written and read by two handles, as here and in CoopNet
local K = coop8_link
local keep = { new_t = K.new_t, old_t = K.old_t, old = K.old, off = K.off, r = K.r, w = K.w, rt = K.rt, wt = K.wt, n = K.n, seen = K.seen, text = K.text, names = K.names, files = coop8_link_files, says = coop8_link.ev_says }
fs.write("t_link_a.dat", "") fs.write("t_link_b.dat", "")
K.r, K.w, K.rt, K.wt, K.names, K.seen, K.text = nil, nil, nil, nil, { r = "t_link_a.dat", w = "t_link_b.dat" }, nil, nil
local ok, err = pcall(function()
    local other = io.open("t_link_a.dat", "r+b") other:setvbuf("no")
    local mine = io.open("t_link_b.dat", "r+b") mine:setvbuf("no")
    local function put(k, text) other:seek("set", 0) other:write(string.format("L %d %d\n%s\nE %d\n", k, #text, text, k)) end
    put(1, "first\n")
    T("read", coop8_link_read() == "first\n", coop8_link_read())
    put(2, ("x"):rep(30000) .. "\n")
    T("a long one", #(coop8_link_read() or "") == 30001, #(coop8_link_read() or ""))
    local stale = 0
    for i = 3, 200 do put(i, "text " .. i) if coop8_link_read() ~= "text " .. i then stale = stale + 1 end end
    T("never an old one", stale == 0, stale)
    other:seek("set", 0) other:write("L 900 9\nhalf")
    T("a torn one: the last whole one", coop8_link_read() == "text 200", coop8_link_read())
    local wrong = 0
    for i = 1, 200 do
        local text = "S " .. i .. "\n" .. ("y"):rep((i * 37) % 900)
        coop8_link_write(text)
        mine:seek("set", 0)
        local _, got = U(mine:read(4096))
        if got ~= text then wrong = wrong + 1 end
    end
    T("written whole", wrong == 0, wrong)
    -- (review 2026-12-22) a text over 4096 bytes is read in two goes: a shorter one written over it in between leaves its old end
    -- standing, and the two were taken as one whole text
    local real, cut = K.r, nil
    put(5000, ("a"):rep(9000))
    K.r = { seek = function(_, ...) return real:seek(...) end, close = function() end, read = function(_, n)
        local s = real:read(n)
        if not cut then cut = true local at = real:seek() put(5001, ("b"):rep(6000)) real:seek("set", at) end
        return s
    end }
    local mix = coop8_link_read()
    K.r = real
    T("no text made of two", mix == ("b"):rep(6000) or mix == ("a"):rep(9000), tostring(#(mix or "")) .. " " .. tostring(mix and (mix:gsub("(.)%1*", "%1"))))
    -- (the race test in dev/cstest, 2026-12-22) a write still going on when the reader starts and done before it ends: the front of
    -- the new text, the middle of the old one, the new end
    put(7000, ("a"):rep(9000)) coop8_link_read()
    other:seek("set", 0) other:write("L 7001 9000\n" .. ("b"):rep(1000))
    local reads = 0
    K.r = { seek = function(_, ...) return real:seek(...) end, close = function() end, read = function(_, n)
        local s = real:read(n)
        reads = reads + 1
        if reads == 1 then local at = real:seek() put(7001, ("b"):rep(9000)) real:seek("set", at) end
        return s
    end }
    mix = coop8_link_read()
    K.r = real
    T("no text from a write still going on", mix == ("b"):rep(9000) or mix == ("a"):rep(9000), mix and (mix:gsub("(.)%1*", "%1")))
    -- CoopNet doesn't use the kept-open file (it couldn't open it, an older one put back) and writes the .txt: seen, and used
    K.names.old = "t_link_old.txt"
    local run = "@R 1\n"
    put(6000, "from an earlier run")
    coop8_link_read()
    fs.write("t_link_old.txt", "@R 0\nleft behind")
    for _ = 1, 3 do K.new_t, K.old_t = os.clock() - 10, -100 coop8_link_read() end
    T("a .txt left behind changes nothing", coop8_link_read() == "from an earlier run", coop8_link_read())
    for i = 1, 3 do fs.write("t_link_old.txt", run .. i) if K.r then K.new_t, K.old_t = os.clock() - 10, -100 end coop8_link_read() end
    T("a live .txt beside a dead file is used", coop8_link_read() == run .. 3, coop8_link_read())
    fs.write("t_link_old.txt", "@R 2\nnew run") coop8_link_read()
    put(6001, "alive again") K.rt = nil
    T("CoopNet started again: the kept-open file again", coop8_link_read() == "alive again", coop8_link_read())
    K.names.old = nil
    local t0 = os.clock()
    for i = 1, 1000 do put(1000 + i, "z") coop8_link_read() coop8_link_write("w" .. i) end
    local ms = (os.clock() - t0) * 1000 / 1000
    T("cheap: under 0.1 ms for a write and a read", ms < 0.1, ms)
    out[#out + 1] = string.format("%.3f ms", ms)
    other:close() mine:close()
end)
if K.r then pcall(K.r.close, K.r) end
if K.w then pcall(K.w.close, K.w) end
K.new_t, K.old_t, K.old, K.off = keep.new_t, keep.old_t, keep.old, keep.off
K.r, K.w, K.rt, K.wt, K.n, K.seen, K.text, K.names = keep.r, keep.w, keep.rt, keep.wt, keep.n, keep.seen, keep.text, keep.names
K.ev_says = keep.says
if not ok then return "FAIL error: " .. tostring(err) end
local st = "\n" .. (fs.read("coopnet_status.txt") or "")
if st:find("\nstate=running") and coop8_in_play() then T("this game's link runs in place", st:find("\nlinkInPlace=1") ~= nil, st:match("linkInPlace=%d")) end
return (bad == 0 and "PASS " or "FAIL " .. bad .. " of ") .. n .. " " .. table.concat(out, "; ")
