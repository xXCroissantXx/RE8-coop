-- t_body_look.lua (dev, no game: ruletest.py enemies t_body_look): Rose's doll (one body) comes out at one spot by our own story in the very look in
-- which a friend's waiting word for another spot is due. Spots are looked at in no fixed order: with the word first, ours was put away and both
-- spots were said, one after the other (bots 2026-12-29, 012 then 011 in one ms). What came out is noted first now: one word, and it stays.
local E, bad, n = coop8_enemies, {}, 0
if not E.poll_presence then return "FAIL not there yet" end
local function is(what, got, want) n = n + 1 if got ~= want then bad[#bad + 1] = what .. ": " .. tostring(got) .. ", want " .. tostring(want) end end
local say, bodies = coop8_send_event, E.bodies_of
E.bodies_of = function() return 1 end
local clock = os.clock() + 1
local function look(names, own, asked, finished)
    local sent, calls = {}, {}
    coop8_send_event = function(m) sent[#sent + 1] = m:match("%d+$") end
    E.live, E.tracked, E.spawned, E.done, E.spawn_applying, E.spawn_retry, E.pending_spawn = {}, {}, {}, {}, {}, {}, {}
    E.came_t, E.been, E.left, E.said, E.appear, E.told_t, E.spawn_t = {}, {}, {}, {}, {}, -100, -100
    for _, s in ipairs(names) do
        local id = "t/em1800_SpawnInfo_" .. s
        local out = s == own
        E.live[id] = { inst = out and { call = function() end, get_field = function() end } or nil, info = { get_field = function() end, call = function(_, m)
            if m == "get_isSpawned" then return out end if m == "get_isCompleted" then return false end
            if m == "requestSuspend" or m == "requestSpawn" then calls[#calls + 1] = m .. " " .. s end end } }
        E.spawned[id], E.done[id], E.appear[id] = false, false, ""
    end
    E.pending_spawn["t/em1800_SpawnInfo_" .. asked] = os.clock()
    E.pending_done = finished and { ["t/em1800_SpawnInfo_" .. finished] = os.clock() } or {}
    clock = clock + 0.3
    E.poll_presence(clock)
    return table.concat(sent, " "), table.concat(calls, " ")
end
-- (both ways round, and among more spots: one of them has the word first in the table's own order)
local S = { "010", "011", "012", "014", "015", "016", "017", "018", "019" }
for _, a in ipairs(S) do for _, b in ipairs(S) do if a ~= b then
    local s, c = look(S, a, b)
    if s ~= a or c ~= "" then is("out at " .. a .. ", asked for " .. b .. ": said, done", s .. " | " .. c, a .. " | ") else n = n + 1 end
end end end
-- nothing of ours came out: the friend's word is followed as ever
local s, c = look(S, nil, "012") is("only asked: brought out", c, "requestSpawn 012")
-- one that comes out while a scene plays here is marked so, noted first or not (E.out_in_scene)
local scene = coop8_event_running
coop8_event_running = function() return true end
for _, asked in ipairs({ "012", "none" }) do
    E.out_in_scene = {}
    look(S, "011", asked, "011") is("out in a scene, asked for " .. asked, E.out_in_scene["t/em1800_SpawnInfo_011"], true)
end
coop8_event_running = scene E.out_in_scene, E.pending_done = {}, {}
coop8_send_event, E.bodies_of = say, bodies
E.live, E.tracked, E.spawned, E.done, E.spawn_retry, E.pending_spawn, E.said = {}, {}, {}, {}, {}, {}, {}
return #bad == 0 and "PASS " .. n .. " checks" or "FAIL " .. #bad .. " of " .. n .. ": " .. table.concat(bad, "; "):sub(1, 700)
