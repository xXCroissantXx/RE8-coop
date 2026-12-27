-- t_split_pads_rules.lua (rule test, no game): whose controller is whose (coop8_split.lua). seen = { [device number] = buttons }
local n, bad = 0, {}
local function eq(what, got, want) n = n + 1 if got ~= want then bad[#bad + 1] = what .. ": " .. tostring(got) .. " not " .. tostring(want) end end
if not coop8_split_claim then return "FAIL coop8_split_claim missing" end
local claim = coop8_split_claim
local A, B2 = 32, 128          -- (A and B on an Xbox controller)
-- keyboard and controller: the first press is player 2's
local kp, st = { "keyboard", "pad" }, nil
st = claim(st, { [16] = 0, [17] = 0 }, kp) eq("nobody pressed", st.has[2], nil)
st = claim(st, { [16] = A, [17] = 0 }, kp) eq("press: player 2", st.has[2], 16) eq("the keyboard player has none", st.has[1], nil)
st = claim(st, { [16] = 0, [17] = A }, kp) eq("another controller changes nothing", st.has[2], 16)
-- two controllers: player 1 first, then player 2
local pp = { "pad", "pad" }
st = claim(nil, { [16] = 0, [17] = 0 }, pp)
st = claim(st, { [16] = 0, [17] = A }, pp) eq("first press: player 1", st.has[1], 17) eq("player 2 still to come", st.has[2], nil)
st = claim(st, { [16] = 0, [17] = A }, pp) eq("held: once", st.has[2], nil)
st = claim(st, { [16] = 0, [17] = 0 }, pp) st = claim(st, { [16] = 0, [17] = B2 }, pp) eq("a second press on it", st.has[2], nil)
st = claim(st, { [16] = B2, [17] = 0 }, pp) eq("the other: player 2", st.has[2], 16) eq("player 1 keeps theirs", st.has[1], 17)
-- both in the same moment: never two for one, and each has one
local both = claim(claim(nil, { [16] = 0, [17] = 0 }, pp), { [16] = A, [17] = A }, pp) eq("same moment, player 1", both.has[1], 16) eq("same moment, player 2", both.has[2], 17)
-- a button already held when it starts: let go first
st = claim(nil, { [16] = A }, kp) eq("held at the start", st.has[2], nil)
st = claim(st, { [16] = 0 }, kp) st = claim(st, { [16] = A }, kp) eq("let go and pressed", st.has[2], 16)
-- pushed sticks are no press
st = claim(claim(nil, { [16] = 0 }, kp), { [16] = 1048576 }, kp) eq("a stick", st.has[2], nil)
-- unplugged: only that player is asked again
st = { has = { 17, 16 }, down = {} }
st = claim(st, { [16] = 0 }, pp) eq("player 1's is gone", st.has[1], nil) eq("player 2 plays on", st.has[2], 16)
st = claim(st, { [16] = A }, pp) eq("player 2's press gives nobody theirs", st.has[1], nil)
st = claim(st, { [16] = 0, [18] = A }, pp) eq("plugged in with a button down", st.has[1], nil)
st = claim(st, { [16] = 0, [18] = 0 }, pp) st = claim(st, { [16] = 0, [18] = A }, pp) eq("the new one", st.has[1], 18)
-- the word between the two games: player 1's says who has what; player 2's says what it remembers
eq("word", coop8_split_pad_word({ 17, 16 }), "splitpad 17 16") eq("word, one", coop8_split_pad_word({ nil, 16 }), "splitpad - 16") eq("word, none", coop8_split_pad_word({}), "splitpad - -")
local h = coop8_split_pad_take("splitpad 17 16") or {} eq("take 1", h[1], 17) eq("take 2", h[2], 16)
h = coop8_split_pad_take("splitpad - 16") or {} eq("take none", h[1], nil) eq("take the other", h[2], 16)
for _, t in ipairs({ "splitpad", "splitpad 1", "splitpad a b", "splitpad 16 16", "splitpad 1 2 3" }) do eq("junk " .. t, coop8_split_pad_take(t), nil) end
-- which game decides: player 1's, or whoever is alone
eq("player 1 decides", coop8_split_pad_leads(1, true), true) eq("player 2 follows", coop8_split_pad_leads(2, true), false) eq("player 2 alone", coop8_split_pad_leads(2, false), true)
-- a game just started takes over what the other one remembers, if it's still plugged in
h = coop8_split_pad_adopt({}, { 17, 16 }, { [16] = 0, [17] = 0 }) eq("taken over 1", h[1], 17) eq("taken over 2", h[2], 16)
h = coop8_split_pad_adopt({}, { 17, 16 }, { [16] = 0 }) eq("unplugged meanwhile", h[1], nil) eq("still there", h[2], 16)
h = coop8_split_pad_adopt({ 18 }, { 17, 16 }, { [16] = 0, [17] = 0, [18] = 0 }) eq("own claim stays", h[1], 18) eq("the missing one", h[2], 16)
h = coop8_split_pad_adopt({ 16 }, { 17, 16 }, { [16] = 0, [17] = 0 }) eq("not twice", h[2], nil)
-- two whole games, linked: what each works out from its own look at the controllers and the other's word (turn = one look, 0.25 s)
local turn, says = coop8_split_turn or function(st) return st or { has = {} } end, coop8_split_says or function() return {} end
local function game(player, start) return { player = player, start = start, st = nil } end
local function look(g, other, inputs, seen, now, linked)
    g.st = turn(g.st, { player = g.player, inputs = inputs, seen = seen, other_here = linked, other_has = linked and other.st and other.st.has or nil, now = now, start = g.start }) or { has = {} }
end
local function play(a, b, inputs, from, to, presses, link_from)      -- presses(t) -> buttons of 16 and 17
    for i = 0, math.floor((to - from) / 0.25) do
        local t = from + i * 0.25
        local x, y = presses(t, i)
        local seen = { [16] = x or 0, [17] = y or 0 }
        if a then look(a, b, inputs, seen, t, b ~= nil and t >= (link_from or 0)) end
        if b then look(b, a or {}, inputs, seen, t, a ~= nil and t >= (link_from or 0)) end
    end
end
local function has(g) return tostring(g.st.has[1]) .. " " .. tostring(g.st.has[2]) end
local function tap16(_, i) return i % 4 == 1 and 32 or 0 end
local a, b = game(1, 0), game(2, 30)
play(a, nil, { "keyboard", "pad" }, 0, 30, function() return 0 end) play(a, b, { "keyboard", "pad" }, 30, 40, tap16, 31)
eq("keyboard and controller: player 2 gets it", has(b), "nil 16") eq("and player 1's game knows", has(a), "nil 16")
a, b = game(1, 0), game(2, 30)
play(a, nil, { "pad", "pad" }, 0, 30, function(_, i) return 0, i % 4 == 1 and 32 or 0 end) play(a, b, { "pad", "pad" }, 30, 40, tap16, 31)
eq("two controllers: first come", has(a) .. " " .. has(b), "17 16 17 16")
a = game(1, 100) play(a, b, { "pad", "pad" }, 100, 110, tap16, 101)
eq("player 1's game started again: player 2 keeps theirs, whatever they press", has(b), "17 16") eq("and player 1 gets theirs back", has(a), "17 16")
b = game(2, 200) play(a, b, { "pad", "pad" }, 200, 210, function(_, i) return 0, i % 4 == 1 and 32 or 0 end, 201)
eq("player 2's game started again: the same", has(a) .. " " .. has(b), "17 16 17 16")
b = game(2, 300) play(nil, b, { "keyboard", "pad" }, 300, 320, tap16)
eq("player 2's game alone gets on by itself", has(b), "nil 16")
-- what stands in the middle of a half
local function said(...) return table.concat(says(...) or {}, " | ") end
local cfg = { inputs = { "pad", "pad" } }
eq("nothing to say", said(1, "ok", cfg, "have", 17, 100), "") eq("asked", said(1, "ok", cfg, "ask", nil, 100), "Player 1: press any button on your controller")
eq("player 1 first", said(2, "ok", cfg, "ask", nil, 100), "Player 1 first.") eq("then player 2", said(2, "ok", cfg, "ask", 17, 100), "Player 2: press any button on your controller")
eq("the keyboard's player needs no turn", said(2, "ok", { inputs = { "keyboard", "pad" } }, "ask", nil, 100), "Player 2: press any button on your controller")
eq("opened by hand", said(1, "ok", nil, nil, nil, 6), "This is player 1's split-screen game. | Close it and start both games with Split screen.cmd.")
eq("opened by hand, not said at once", said(1, "ok", nil, nil, nil, 1), "") eq("no save folder comes first", said(1, "bad", nil, nil, nil, 6):match("^[^|]+"), "This game can't reach its split-screen saves. Nothing will be saved. ")
if #bad > 0 then return "FAIL " .. #bad .. "/" .. n .. ": " .. table.concat(bad, "; ") end
return "PASS " .. n .. " checks"
