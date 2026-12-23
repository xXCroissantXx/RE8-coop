-- t_altar_kept.lua: what is kept of a friend's word about Rose's altar, and for how long (review 2026-12-23)
local bad, n = {}, 0
local function want(name, got, w) n = n + 1 if tostring(got) ~= tostring(w) then bad[#bad + 1] = name .. ": " .. tostring(got) .. " (want " .. tostring(w) .. ")" end end
local R, W = coop8_rose, coop8_rose_altar_whole
if not W then return "FAIL coop8_rose_altar_whole is missing" end
-- told to a friend who joins: ours and what the others told us
want("nothing known", W(nil, nil), "nil")
want("ours alone", W("1 A", nil), "1 A")
want("only told (our hall isn't loaded)", W(nil, { stage = 1, A = true }), "1 A")
want("both", W("1 B", { stage = 1, A = true }), "1 AB")
want("ours is behind", W("1 -", { stage = 3, A = true, B = true, C = true }), "3 ABC")
want("ours is ahead", W("2 ABC", { stage = 1, B = true }), "2 ABC")
-- forgotten with the world it belongs to
local keep_w, keep_s = R.altar_want, R.altar_said
local J, F = (coop8_world_jump_listeners or {}).rose, (coop8_world_forget or {}).rose
want("hears our jumps", type(J), "function") want("hears the worlds go", type(F), "function")
if J and F then
    for _, k in ipairs({ "load", "new", "retry" }) do
        R.altar_want = { stage = 1, A = true } J(k)
        want("our own " .. k .. ": the friend's word goes (their answer to our hello brings it back)", R.altar_want, "nil")
    end
    R.altar_want, R.altar_said = { stage = 1 }, "1 -" F("theirs")
    want("the friend's world went", R.altar_want, "nil") want("... ours stays", R.altar_said, "1 -")
    R.altar_want = { stage = 1 } F("mine")
    want("our world went", R.altar_said, "nil") want("... theirs stays", type(R.altar_want), "table")
end
-- the story reads empty for a frame now and then
local L = coop8_rose_left
want("a stray reading isn't leaving her story", L and L(1), "false") want("... nor two", L and L(2), "false") want("three in a row are", L and L(3), "true")
R.altar_want, R.altar_said = keep_w, keep_s
return #bad == 0 and "PASS " .. n or "FAIL " .. #bad .. " of " .. n .. ": " .. table.concat(bad, "; ")
