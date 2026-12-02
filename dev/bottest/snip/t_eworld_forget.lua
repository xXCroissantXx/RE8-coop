-- t_eworld_forget.lua (dev test, instant): "eworld <kind>" - the friend's world restarted - makes this game forget
-- what it kept of the friend's old world's enemies. Found on the bots (2026-12-01): kept, they finished or put back a
-- lycan alive in the friend's new world, missing here only.
--   * a load or a New Game ("eworld load" / "eworld new"): all of it - its finished spawn points (friend_done), the
--     finishes, kills and spawns waiting for an enemy to come out here (pending_done / _kill / _spawn) and our
--     requests for the enemies it had out (spawn_retry);
--   * a Restart ("eworld retry": its world back at its last checkpoint): its finished points, waiting spawns and our
--     requests, but not the finishes and kills waiting here - those made before the checkpoint still stand there
--     (review 2026-12-02: forgotten, the friend's dead lycan came out alive here); the friend's game takes back the
--     ones its Restart undid, one by one: "eundo <id>" forgets that point's finish and kill (and only that point's).
local E = coop8_enemies
if not (E and E.friend_done and E.pending_done and E.pending_kill and E.pending_spawn and E.spawn_retry) then
    return "FAIL coop8_enemies state missing"
end
local KINDS = { "friend_done", "pending_done", "pending_kill", "pending_spawn", "spawn_retry" }
local X, Y = "__t_eworld/em_fake_SpawnInfo", "__t_eworld/em_other_SpawnInfo"
local function put(id)
    E.friend_done[id], E.pending_done[id], E.pending_kill[id] = true, os.clock(), true
    E.pending_spawn[id], E.spawn_retry[id] = os.clock(), { n = 0, t = os.clock() + 1e6 }
end
local function left(id)
    local t = {}
    for _, k in ipairs(KINDS) do if E[k][id] ~= nil then t[#t + 1] = k end end
    return table.concat(t, ",")
end
local function clean() for _, k in ipairs(KINDS) do E[k][X], E[k][Y] = nil, nil end end
local function feed(line)               -- as a line from the friend: through every script's handler
    for _, h in ipairs(coop8_event_handlers or {}) do pcall(h, line) end
end
local out, bad = {}, 0
local function check(what, got, want)
    if got ~= want then bad = bad + 1 end
    out[#out + 1] = string.format("%s %s: [%s] (want [%s])", got == want and "PASS" or "FAIL", what, got, want)
end
put(X)
feed("eworld_x load")                   -- not the line: kept
check("another line", left(X), "friend_done,pending_done,pending_kill,pending_spawn,spawn_retry")
feed("eworld load")
check("the friend's load", left(X), "")
put(X)
feed("eworld new")
check("the friend's New Game", left(X), "")
put(X)
feed("eworld retry")
check("the friend's Restart: its finishes and kills before the checkpoint kept", left(X), "pending_done,pending_kill")
clean()
put(X) put(Y)
feed("eundo " .. X)
check("eundo: that point's finish and kill forgotten", left(X), "pending_spawn,spawn_retry")
check("eundo: another point's kept", left(Y), "friend_done,pending_done,pending_kill,pending_spawn,spawn_retry")
clean()
return (bad == 0 and "PASS all" or ("FAIL " .. bad)) .. "\n" .. table.concat(out, "\n")
