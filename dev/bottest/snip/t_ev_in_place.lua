-- t_ev_in_place.lua (bot test, 2026-12-23): an event sent costs next to nothing. Each one opened and rewrote a file, 5 ms of a frame
-- (three in one frame: the 14-18 ms hitches). The lines go through a kept-open file when our CoopNet says it reads it, else the .txt.
local bad, out = {}, {}
local function T(name, ok, more) if not ok then bad[#bad + 1] = name .. (more ~= nil and (" (" .. tostring(more) .. ")") or "") end end
if type(coop8_ev_write) ~= "function" then return "FAIL t_ev_in_place: no coop8_ev_write" end
local K = coop8_link
local keep = { e = K.e, et = K.et, en = K.en, says = K.ev_says, name = K.names.e, old = K.names.ev_old }
fs.write("t_ev_a.dat", "") fs.write("t_ev_old.txt", "")
K.e, K.et, K.en, K.names.e, K.names.ev_old = nil, nil, nil, "t_ev_a.dat", "t_ev_old.txt"
local ok, err = pcall(function()
    K.ev_says = false
    coop8_ev_write("1\tone\n")
    T("not announced: the .txt", fs.read("t_ev_old.txt") == "1\tone\n" and (fs.read("t_ev_a.dat") or "") == "")
    K.ev_says = true
    local lines = {}
    for i = 1, 200 do lines[i] = (1766490000000 + i) .. "\tdoor sm81_133_WoodDoor_00_Door_Dynamic@25.5,-34.3,91.9 887278378 0 0.0 -70.0 0" end
    local text = table.concat(lines, "\n") .. "\n"
    local t0 = os.clock()
    for _ = 1, 200 do coop8_ev_write(text) end
    local ms = (os.clock() - t0) * 1000 / 200
    out[#out + 1] = string.format("%.3f ms", ms)
    T("cheap: under 0.2 ms", ms < 0.2, ms)
    local n, got = coop8_link_unpack(fs.read("t_ev_a.dat") or "")
    T("written whole", got == text, n)
    coop8_ev_write("7\tshort\n")
    T("a shorter one after a longer one", select(2, coop8_link_unpack(fs.read("t_ev_a.dat") or "")) == "7\tshort\n")
    -- what CoopNet says, from the head of its text only
    T("announced", coop8_ev_told("@R 5\n@P 0 -\n@O 1\n@V\n") == true)
    T("not announced", coop8_ev_told("@R 5\n@P 0 -\n@V\n1\t0\tx\n") == false and coop8_ev_told(nil) == false)
    -- a file that fails: the .txt again
    pcall(K.e.close, K.e)
    coop8_ev_write("8\tafter a failure\n")
    T("a failing file: the .txt", fs.read("t_ev_old.txt") == "8\tafter a failure\n", fs.read("t_ev_old.txt"))
end)
if K.e then pcall(K.e.close, K.e) end
K.e, K.et, K.en, K.ev_says, K.names.e, K.names.ev_old = keep.e, keep.et, keep.en, keep.says, keep.name, keep.old
if not ok then return "FAIL t_ev_in_place: error " .. tostring(err) end
local st = "\n" .. (fs.read("coopnet_status.txt") or "")
if st:find("\nstate=running") and coop8_in_play() then T("this game's events go in place", K.ev_says == true and K.e ~= nil, tostring(K.ev_says)) end
if #bad > 0 then return "FAIL t_ev_in_place: " .. table.concat(bad, "; ") end
return "PASS t_ev_in_place: " .. table.concat(out, " ")
