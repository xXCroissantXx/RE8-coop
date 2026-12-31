-- coop8_join.lua: village-coop, drop-in / drop-out.
--
-- Either player can start, stop and come back at any time. When the friend appears (their game starts, they pick
-- you in "Join a friend", or the link comes back), the two games pick a host and a joiner:
--   * each game counts the seconds it has been playing WITHOUT the friend (reset once you've been together a
--     minute); the number goes along in the "hello" each game sends when the friend appears (coop8_ghost.lua);
--   * the game that played alone longer is the host, the newcomer is the joiner; within ALONE_TIE s of each other
--     (both started together, a dropped link that came back) nobody is, and everything is shared both ways as before.
-- The joiner:
--   1. sends nothing of its own state (story steps, chapter changes, doors, enemies, items: coop8_join_allows) so
--      its save can't move the host's game, and doesn't answer the hello with its state; the host answers with all
--      of its own, plus "chapternow <chapter>" (but in the host's own world its player's hits are told: in_hosts_world);
--   2. goes to the host's chapter if it is behind (the story module's chapter follow, all its checks). If it is
--      AHEAD, it never pulls the host forward: both see a message and nothing moves;
--   3. in the host's chapter, asks for everything again ("joinsync") and waits until no story step is left to
--      take; then it goes to the host's side (the co-op menu's "Go to my friend") and the join is over: from then on
--      both games share both ways.
-- Dropping out needs nothing here: the friend's body hides after 3 s, enemies they ran come back after 2 s
-- (coop8_ghost.lua, coop8_enemies.lua), and the next hello starts the above again.
-- After the join (owner 2026-12-05: "an auto catch up feature so the friend is always on the same page as the host"):
--   * the guest asks the host where its story is ("storyask") every STORY_ASK_EVERY s while nothing is going on, and
--     takes the steps it is missing (coop8_story.lua: the answer is the host's chapter and story steps, forward only);
--     while an answer leaves it behind on the same steps, it asks less and less often (up to STORY_ASK_MAX s);
--   * "Catch up to the host" (the co-op menus) runs the join's catch-up again: steps 2 and 3 above.
-- The guest can also load the host's world itself (2026-12-15, coop8_hostworld.lua): from the main menu, or "Load the
-- host's world" in the co-op menus - also the way out for a joiner who is behind or ahead. Back in play it joins again
-- from the start (coop8_join_after_world).

local GEN = (coop8_join_gen or 0) + 1
coop8_join_gen = GEN
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local ref_log = log
local function log(msg) if ref_log then pcall(ref_log.info, "[coop8_join] " .. tostring(msg)) end end

local ALONE_TIE = 20          -- s: closer than this, nobody is host
local TOGETHER_RESET = 60     -- s together: the "alone" count starts again from 0
local CHAPTER_LIMIT = 300     -- s to reach the host's chapter
local STORY_QUIET = 8         -- s with no story step waiting: caught up
local STORY_LIMIT = 600       -- s to catch up with the story in the host's chapter
local ASK_ROUNDS = 3          -- times to ask for everything again while still behind
local NEAR = 12               -- m: nearer than this to the host, no move at the end
local ASK_AGAIN, ASK_LIMIT = 10, 60   -- s: ask the host for its state again / give up
local LEAVE_AFTER = 30        -- s without the friend: they left, the roles end
local STEP_EVERY = 0.5        -- s between joiner steps (each reads our chapter: a scene-wide search; review 2026-11-29)
local APART_WAIT = 20         -- s: how long two who were together are in different chapters before it is said
local WHERE_EVERY = 20        -- s: a joiner behind / ahead asks the host which chapter it is in now ("joinwhere")
local STORY_ASK_EVERY = 90    -- s: a guest asks the host where its story is ("storyask")
local STORY_ASK_MAX = 720     -- s: ... at most this far apart while the answers leave it behind on the same steps
local STORY_HOLD_NOTE = 60    -- s: an ask that has been due this long says in the log what holds it
local STORY_HOLD_GAP = 5      -- s: not checked for longer (not a guest, or not due): a new hold

local J = coop8_join_state or { alone = 0, together = 0, role = nil, phase = nil }
coop8_join_state = J
J.msg, J.msg_t = J.msg, J.msg_t or -100
local function say(text, why) J.msg, J.msg_t, J.msg_force = text, os.clock(), false log(text .. (why and (" (" .. why .. ")") or "")) end
-- for the other scripts' messages; force: shown even with co-op messages off (the answer to the player's own action)
function coop8_join_say(text, force) if coop8_join_gen == GEN then say(text) J.msg_force = force == true end end

-- Parties of up to 4 (2026-12-22): the join itself is with the host alone (on a guest: friend 1). Each friend's own: are
-- they in another chapter, and their version.
if coop8_slot_fields then
    coop8_slot_fields("join", J, { "friend_apart", "ver", "ver_said" }, function() return {} end)
    coop8_ev_words(coop8_ev_any, "joinbehind joinahead joindone modver")
    coop8_ev_words(coop8_ev_host, "joinwhere")
end
local function from_friend(from) return (from or 1) == 1 or (coop8_is_host_now ~= nil and coop8_is_host_now()) end

function coop8_join_alone() return J.alone end
function coop8_join_role() return J.role end
-- A co-op session (coop8_lobby.lua, v0.4) decides the roles: its host (the Steam lobby's owner) is the host, the one
-- who joined it is the joiner, whoever played alone longer. "host", "joiner" or nil (nil: the pick below). The lobby
-- script sets it while the session lasts and clears it when the session ends (the friend is often not "here" then:
-- at the main menu nobody sends their body); "Leave co-op" clears it too.
function coop8_join_force(role)
    if role ~= "host" and role ~= "joiner" then role = nil end
    if J.forced ~= role then log("role forced: " .. tostring(role)) end
    J.forced = role
end
function coop8_join_forced() return J.forced end
function coop8_join_host_chapter() return J.host_chapter end      -- (nil: not told, or we're the host)
-- Whose objectives this game shows (coop8_goals.lua): a guest follows the host's; a joiner only once it stands in the
-- host's chapter catching up ("story"). Behind, ahead or still waiting for the host's chapter it plays its own chapter,
-- maybe for hours: its own goals (review 2026-11-29).
function coop8_join_following() return J.role == "guest" or (J.role == "joiner" and J.phase == "story") end
-- A joiner in another chapter than the host's ("behind" / "ahead"): on another map, so neither can get the other up
-- (coop8_revive.lua). The host hears it as joinbehind / joinahead, and that it's over as joindone.
function coop8_join_apart() return (J.role == "joiner" and (J.phase == "behind" or J.phase == "ahead")) or J.friend_apart == true end
-- friend k (1 to 3) in another chapter than ours; and the friends heard from who are not (their places, coop8_friends_here)
function coop8_friend_apart(k)
    local was = coop8_use(k)
    local a = coop8_join_apart()
    coop8_use(was)
    return a == true
end
function coop8_friends_near(now)
    local out = {}
    for _, f in ipairs(coop8_friends_here and coop8_friends_here(now) or {}) do if not coop8_friend_apart(f.k) then out[#out + 1] = f.k end end
    return out
end

-- What a joiner may send: only the join talk (and the enemy tie-break number, which carries no state).
-- (2026-11-29) and the joiner's own body: its look (gparts) and its weapon / arms / sounds / what it carries (the w...
-- lines of coop8_weapons.lua and coop8_carry.lua: they only change how its body looks in the host's game). Held back,
-- the host saw the joiner with no knife for the whole join (bots). (2026-11-30) its character (look) and the discard
-- drops both ways (idrop / idropok, coop8_items.lua): a gift between players, no world state; held back, the host
-- saw the joiner as Ethan for the whole join, and a host's discard came back to the host while the joiner kept it too
-- (review).
local ALLOW = { "^hello", "^join", "^erank ", "^goalsask$", "^gparts ", "^wequip ", "^wres ", "^wpose ", "^wsnd ", "^wshot ", "^wrkt ", "^wrke ", "^wbomb ", "^wblast ",
    "^wlegs ", "^wext ", "^wjack ", "^wpick ", "^wcarry ", "^wmech ", "^wcsnd ", "^wback ", "^wparts ", "^lobbystart ", "^look ", "^merc ", "^idrop ", "^idropok ", "^hp ", "^edown ", "^ehide ", "^esee ", "^worldask ", "^modver ",
    "^down$", "^up$", "^gameover$", "^aroom ", "^skipvote " }       -- (audit 2026-12-18: the joiner's down / up / real death, coop8_revive.lua)
-- (2026-12-27) and, once it is in the host's world, its own player's hits and kills: held back for the ~12 s of a usual join, they were never
-- told (a boss's health was put back to the host's). Only while such a hit is being told: coop8_join_our_hit(f) runs f.
local HITS = { ehn = true, ehd = true, ehp = true, ekill = true }
-- In this host's world, and in the chapter the host is in? H.borrowed alone stays true when the host leaves, for the next chapter and in
-- another host's game: a kill there would have waited in that game and killed its enemy as it came (review 2026-12-27).
local function in_hosts_world()
    local H, S = coop8_hostworld, coop8_coopsave
    if not (H and H.borrowed == true and S and S.coop == true and S.host ~= nil) then return false end
    if J.phase == "behind" or J.phase == "ahead" or J.host_chapter == nil then return false end
    return coop8_current_chapter ~= nil and coop8_current_chapter() == J.host_chapter
        and coop8_coopsave_host ~= nil and coop8_coopsave_host() == S.host
end
function coop8_join_our_hit(f)
    J.our_hit = true
    local ok, err = pcall(f)
    J.our_hit = nil
    if not ok then error(err, 0) end
end
function coop8_join_allows(text)
    if coop8_join_gen ~= GEN or J.role ~= "joiner" then return true end
    text = tostring(text)
    for _, p in ipairs(ALLOW) do if text:find(p) then return true end end
    return J.our_hit == true and HITS[text:match("^%S+") or ""] == true and in_hosts_world()
end

-- The two games' mod versions (audit 2026-12-18). Nothing compared them: CoopNet's own version has said 0.80 since
-- v0.4.1 (it only tells sessions apart), "Join a friend" checks none, and two different versions just played on while
-- things didn't arrive. Each game sends "modver <version>" right before every hello (coop8_ghost.lua; a joining game
-- too, see ALLOW); at the hello the two are compared, and a difference is said once, VERSION_NOTE_AFTER s later (the
-- join's own message comes first) and in the log at once. A hello with no modver before it is an older version's.
--   coop8_join_version_note(mine, theirs) -> the line, or nil (the same, or ours unknown). Pure.
local VERSION_NOTE_AFTER = 8
function coop8_join_version_note(mine, theirs)
    if not mine or mine == theirs then return nil end
    if not theirs then return "Your friend has an older Village co-op than your " .. mine .. ": use the same version" end
    return "Your friend has Village co-op " .. theirs .. ", you have " .. mine .. ": use the same version"
end
-- One of the friend's lines (also called by the tests): its version is kept for the hello that follows it.
function coop8_join_version_take(text)
    if coop8_join_gen ~= GEN then return end
    text = tostring(text)
    local v = text:match("^modver (%d[%w%.%-]*)$")        -- (digits, letters, dots: never the game's <tags>)
    if v then if #v <= 16 then J.ver = v end return end
    if not text:match("^hello ?(%S*)$") then return end
    local note = coop8_join_version_note(coop8_version, J.ver)
    J.ver = nil
    if not note or note == J.ver_said then return end
    J.ver_said = note
    J.note, J.note_t = note, os.clock() + VERSION_NOTE_AFTER
    log(note)
end
coop8_event_handlers = coop8_event_handlers or {}
coop8_event_handlers[#coop8_event_handlers + 1] = function(text) coop8_join_version_take(text) end

-- The join is over; the joiner stays the GUEST for the rest of the session (2026-11-28, owner: "the joined guest
-- follows the current host's objectives"): coop8_goals.lua shows the host's goals in the guest's game, and enemy
-- ties go to the host (coop8_enemies.lua). Everything else is shared both ways.
local function finish(why)
    if J.role == "joiner" then
        if coop8_send_event then coop8_send_event("joindone") end
        J.role = "guest"
    end
    J.phase = nil
    log("join over: " .. why .. " (now " .. tostring(J.role) .. ")")
end

-- The friend's hello: who is host?
function coop8_join_on_hello(friend_alone)
    if coop8_join_gen ~= GEN then return end
    local now = os.clock()
    if J.forced == "host" then
        if J.role ~= "host" then J.role, J.phase, J.t = "host", nil, now say("Your friend is joining your session") end
        return
    elseif J.forced == "joiner" then
        if J.role ~= "joiner" and J.role ~= "guest" then
            J.role, J.phase, J.t, J.apart_t = "joiner", "wait_chapter", now, nil
            J.host_chapter, J.host_flows, J.rounds, J.ask_t = nil, nil, 0, nil
            say("Joining the session's host...", "the session decides")
        end
        return
    end
    if friend_alone == nil then J.role, J.phase = nil, nil log("friend's hello has no alone time (older version): sharing both ways") return end
    local mine = J.alone
    if friend_alone - mine > ALONE_TIE then
        J.role, J.phase, J.t, J.apart_t = "joiner", "wait_chapter", now, nil
        J.host_chapter, J.host_flows, J.rounds, J.ask_t = nil, nil, 0, nil
        say("Joining your friend...", string.format("we played alone %.0f s, the friend %.0f s", mine, friend_alone))
    elseif mine - friend_alone > ALONE_TIE then
        J.role, J.phase, J.t = "host", nil, now
        say("Your friend is joining you", string.format("we played alone %.0f s, the friend %.0f s", mine, friend_alone))
    else
        -- a tie: the roles we already have stay (a link that dropped for a moment); with none yet, the enemy
        -- tie-break numbers pick the host (see pick_by_rank)
        log("tie (" .. string.format("%.0f / %.0f s", mine, friend_alone) .. "): " .. (J.role and ("staying " .. J.role) or "host picked by draw"))
    end
end
-- Both started together (or an older version): the numbers both games drew for enemy ties (coop8_enemies.lua,
-- "erank") pick the host, the same way on both sides.
local function pick_by_rank()
    if J.forced then coop8_join_on_hello(0) return end          -- a session decides (see coop8_join_force)
    local fr = coop8_enemies and coop8_enemies.friend_rank
    if not fr or not coop8_enemy_rank or fr == coop8_enemy_rank then return end
    J.role = coop8_enemy_rank < fr and "host" or "guest"
    log("host picked by draw: this game is the " .. J.role)
    if J.role == "guest" and coop8_send_event then coop8_send_event("goalsask") end
    say(J.role == "host" and "You're the host: your friend follows your objectives" or "Your friend is the host: you follow their objectives")
end

coop8_event_handlers = coop8_event_handlers or {}
local function on_event(text, from)
    if coop8_join_gen ~= GEN then return end
    if (from or 1) > 1 and not text:find("^join") then return end          -- (the story's lines: the host's alone)
    local fname, fnode = text:match("^flowsync (%S+) (%S+)$")
    if fname then J.host_flows = J.host_flows or {} J.host_flows[fname] = fnode return end
    -- The host's answer to our "storyask" (a guest keeping up, see the header): a step we are behind on goes to the story
    -- module (forward only); a flow not loaded here, or one we are on or past, is left alone (the host's old chapters'
    -- flows held the story's queue up to 60 s each).
    local aname, anode = text:match("^storyat (%S+) (%S+)$")
    if aname then
        J.host_flows = J.host_flows or {}
        J.host_flows[aname] = anode
        if J.role == "guest" then
            local mine, theirs = tonumber((coop8_story_flows and coop8_story_flows() or {})[aname]), tonumber(anode)
            if mine and theirs and mine < theirs and coop8_story_take then coop8_story_take(aname, anode) end
        end
        return
    end
    local ch = text:match("^chapternow (%S+)$")
    if ch then
        J.host_chapter = ch
        if J.role == "joiner" and J.phase == "wait_chapter" then J.phase_check = true end
        return
    end
    -- The host's own chapter changes (review 2026-11-29): a joiner behind, ahead or catching up must compare with the
    -- host's chapter now, not the one it had when we joined (an ahead joiner waiting for the host stayed a joiner for
    -- good; a behind one reached the host's old chapter and was sent to its side in another chapter's map).
    local _, to = text:match("^chapter (%S+) (%S+)$")
    if to then
        if J.role == "joiner" and J.host_chapter ~= to then J.host_chapter = to log("the host went on to " .. to) end
        return
    end
    -- a joiner behind / ahead asks which chapter we are in (some chapter changes never reach the hook above)
    if text == "joinwhere" then
        local mine = coop8_current_chapter and coop8_current_chapter()
        if mine and coop8_send_event then coop8_send_event(coop8_to and coop8_to(from, "chapternow " .. mine) or "chapternow " .. mine) end
        return
    end
    local behind = text:match("^joinbehind (%S+)$")
    if behind then
        J.friend_apart = true
        if not from_friend(from) then return end             -- (two guests: the host is told)
        say("Your friend's game is in an earlier chapter (" .. coop8_chapter_label(behind) .. "). They can join you with \"Load the host's world\" in their co-op menu.")
        return
    end
    local ahead = text:match("^joinahead (%S+)$")
    if ahead then
        J.friend_apart = true
        if not from_friend(from) then return end
        if coop8_other_story(ahead, coop8_current_chapter and coop8_current_chapter()) then
            say("Your friend's game is in another story (" .. coop8_chapter_label(ahead) .. ").")
            return
        end
        say("Your friend's game is in a later chapter (" .. coop8_chapter_label(ahead) .. "). They can join you with \"Load the host's world\" in their co-op menu.")
        return
    end
    if text == "joindone" then
        J.friend_apart = nil
        if not from_friend(from) then return end
        -- (audit 2026-12-18) only a game that isn't following becomes the host: a joiner / guest, or a game its session
        -- made the joiner, stays so (both thinking themselves the joiner, the first "joindone" made one the host alone)
        if J.role == "joiner" or J.role == "guest" or J.forced == "joiner" then
            log("the friend says its join is over, but this game is the " .. tostring(J.role or J.forced) .. ": roles kept")
            return
        end
        local again = J.role == "host"
        J.role = "host"
        say(again and "Your friend caught up with you" or "Your friend has joined you and follows your objectives")
    end
end
coop8_event_handlers[#coop8_event_handlers + 1] = on_event
coop8_join_on_event = on_event          -- (for the bot tests)

local function joiner_step(now)
    -- twice a second is plenty, and the behind / ahead phases can last hours (review 2026-11-29: every frame cost
    -- about half of the mod's frame time)
    if J.step_t and now >= J.step_t and now - J.step_t < STEP_EVERY then return end
    J.step_t = now
    if J.phase == "wait_chapter" then
        if not J.host_chapter then
            -- the host answers our hello with its state; if that got lost (bot test 2026-11-28: the host's network
            -- plugin restarted just then), ask again: "joinsync" makes the host send everything, "chapternow" included
            if now - J.t > ASK_AGAIN and now - (J.ask_t or 0) > ASK_AGAIN then
                J.ask_t = now
                if coop8_send_event then coop8_send_event("joinsync") end
                log("no answer from the friend's game yet: asked again")
            end
            if now - J.t > ASK_LIMIT then finish("the friend's chapter never came") say("Couldn't join: no answer from your friend's game") end
            return
        end
        local mine = coop8_current_chapter and coop8_current_chapter()
        if not mine then return end                         -- still loading
        -- (2026-12-22) we were together and one of us changed chapter first: the other is usually on its way, in the same
        -- cutscene. Only a difference that lasts APART_WAIT s with no scene running here is told.
        if J.apart_t and mine ~= J.host_chapter then
            if coop8_event_running and coop8_event_running(now) then J.apart_t = now end
            if now - J.apart_t < APART_WAIT then
                -- (some chapter changes are never told: asked meanwhile, else a friend beside us would be "in another chapter")
                if coop8_send_event and (now - (J.where_t or -100) > 5 or now < (J.where_t or 0)) then J.where_t = now coop8_send_event("joinwhere") end
                return
            end
        end
        J.apart_t = nil
        if mine == J.host_chapter and mine == "Mercenaries" then
            -- (no story to catch up with, and everybody starts at the same place: coop8_mercs.lua keeps the run together)
            finish("in The Mercenaries together")
            return
        end
        if mine == J.host_chapter then
            if coop8_settled and not coop8_settled(now) then return end     -- loaded and steady first
            J.phase, J.t, J.quiet_t = "story", now, nil
            if coop8_send_event then coop8_send_event("joinsync") end
            log("in the friend's chapter (" .. mine .. "): asked for everything again")
        elseif coop8_other_story(J.host_chapter, mine) then
            -- (2026-12-22) the main story and Shadows of Rose: nothing to catch up to; the way back is as for "ahead"
            J.phase = "ahead"
            say("Your friend is playing another story (" .. coop8_chapter_label(J.host_chapter) .. "). To play together: F9, \"Load the host's world\".")
            if coop8_send_event then coop8_send_event("joinahead " .. mine) end
        elseif coop8_chapter_rank(J.host_chapter) > coop8_chapter_rank(mine) then
            -- (2026-11-29) no jump into the host's later chapter: the scripted chapter change loads the story but
            -- not the map (bot B: a grey world next to the host). Like a joiner who is ahead: a save from there.
            J.phase = "behind"
            say("Your friend is in a later chapter (" .. coop8_chapter_label(J.host_chapter) .. "). To play together: F9, \"Load the host's world\".")
            if coop8_send_event then coop8_send_event("joinbehind " .. mine) end
        else
            J.phase = "ahead"
            say("Your friend is in an earlier chapter (" .. coop8_chapter_label(J.host_chapter) .. "). To play together: F9, \"Load the host's world\".")
            if coop8_send_event then coop8_send_event("joinahead " .. mine) end
        end
    elseif J.phase == "behind" or J.phase == "ahead" then
        -- played on into the host's chapter by itself (with its map), or - ahead - loaded a save from there as the
        -- message says: now the usual catch-up. ("ahead" had no way out: bot A stayed a joiner for 1.5 h after
        -- loading a save from the host's chapter, everything it sent held back - no knife, no crests, 2026-11-29.)
        local mine = coop8_current_chapter and coop8_current_chapter()
        if mine and mine == J.host_chapter and coop8_settled and coop8_settled(now) then
            J.phase, J.t, J.quiet_t = "story", now, nil
            if coop8_send_event then coop8_send_event("joinsync") end
            log("reached the friend's chapter by playing on (" .. mine .. "): asked for everything again")
        elseif now - (J.where_t or -WHERE_EVERY) >= WHERE_EVERY or (J.where_t and now < J.where_t) then
            J.where_t = now
            if coop8_send_event then coop8_send_event("joinwhere") end
        end
    elseif J.phase == "chapter" then
        local mine = coop8_current_chapter and coop8_current_chapter()
        -- in the host's chapter and settled (in play 6 s, 10 s after the chapter change): only then everything
        -- again (bot B crashed when the host's state arrived 4 s into the new chapter, 2026-11-28 19:56)
        if mine == J.host_chapter and coop8_settled and coop8_settled(now) then
            J.phase, J.t, J.quiet_t = "story", now, nil
            if coop8_send_event then coop8_send_event("joinsync") end
            log("reached the friend's chapter (" .. mine .. "): asked for everything again")
        elseif now - J.t > CHAPTER_LIMIT then
            finish("couldn't reach " .. tostring(J.host_chapter) .. " in " .. CHAPTER_LIMIT .. " s")
            say("Couldn't go to your friend's chapter")
        end
    elseif J.phase == "story" then
        -- the host moved on to another chapter meanwhile (review 2026-11-29): not caught up after all. Decide again
        -- (same chapter / behind / ahead) instead of finishing and going to the host's side in another chapter's map.
        local here_ch = coop8_current_chapter and coop8_current_chapter()
        if here_ch and J.host_chapter and here_ch ~= J.host_chapter then
            J.phase, J.t, J.quiet_t, J.apart_t = "wait_chapter", now, nil, now
            log("the host is in " .. J.host_chapter .. " now and we are in " .. here_ch .. ": deciding again")
            return
        end
        local waiting = coop8_story_pending_count and coop8_story_pending_count() or 0
        local busy = waiting > 0 or (coop8_scene_holds and coop8_scene_holds(now)) or not (coop8_in_play and coop8_in_play())
        if busy then J.quiet_t = nil
        else J.quiet_t = J.quiet_t or now end
        -- Quiet, but still behind the host on a story flow (a step the story module dropped after 90 s, bot test
        -- 2026-11-28: c02_1_Main stopped at 1400 of the host's 1800 behind a scene): ask for everything again, up to
        -- ASK_ROUNDS times, before calling it done.
        if J.quiet_t and now - J.quiet_t > STORY_QUIET and now - J.t > 5 and (J.rounds or 0) < ASK_ROUNDS then
            local behind = nil
            local mine = coop8_story_flows and coop8_story_flows() or {}
            for name, hn in pairs(J.host_flows or {}) do
                local a, b = tonumber(mine[name]), tonumber(hn)
                if a and b and a < b then behind = name .. " " .. a .. " < " .. b break end
            end
            if behind then
                J.rounds = (J.rounds or 0) + 1
                J.quiet_t = nil
                if coop8_send_event then coop8_send_event("joinsync") end
                log("still behind the friend (" .. behind .. "): asked for everything again (round " .. J.rounds .. ")")
                return
            end
        end
        if (J.quiet_t and now - J.quiet_t > STORY_QUIET and now - J.t > 5) or now - J.t > STORY_LIMIT then
            local s = coop8_friend_pos and coop8_friend_pos(now)
            local pm = sdk.get_managed_singleton("app.PropsManager")
            local go = pm and safe(pm.get_field, pm, "<Player>k__BackingField")
            local p = go and safe(function() return go:call("get_Transform"):call("get_Position") end)
            local d = (s and p) and math.sqrt((s.px - p.x) ^ 2 + (s.py - p.y) ^ 2 + (s.pz - p.z) ^ 2) or nil
            if d and d > NEAR and coop8_goto_block_now and coop8_goto_block_now(now) then return end     -- (a moment later)
            if d and d > NEAR and coop8_go_to_friend then pcall(coop8_go_to_friend, now) end
            finish(string.format("caught up (story steps waiting: %d, %s m from the friend)", waiting, d and string.format("%.0f", d) or "?"))
            say("You've joined your friend")
        end
    end
end
coop8_join_step = joiner_step            -- (for the bot tests)

-- "Catch up to the host" (the co-op menus): a guest is a joiner again, from the host's chapter on (joiner_step), and
-- the host answers with everything it has. Only a guest: a host has nobody to catch up to, and a game without roles
-- shares both ways. Returns whether it started.
local function join_again(now)
    J.role, J.phase, J.t, J.apart_t = "joiner", "wait_chapter", now, nil
    J.host_chapter, J.host_flows, J.rounds, J.ask_t = nil, nil, 0, now
    if coop8_send_event then coop8_send_event("joinsync") end
end
-- In play again in the host's world (coop8_hostworld.lua): the join from its start, for a guest or a joiner.
function coop8_join_after_world(now)
    if coop8_join_gen ~= GEN or (J.role ~= "guest" and J.role ~= "joiner") then return false end
    join_again(now)
    log("in the host's world now: joining from the start")
    return true
end
function coop8_join_catch_up(now)
    if coop8_join_gen ~= GEN or J.role ~= "guest" then return false end
    join_again(now or os.clock())
    say("Catching up to the host...", "asked from the co-op menu")
    J.msg_force = true
    return true
end
-- Is a guest's "storyask" due? R: the join state (role, story_ask_t: the last ask, story_every: s between asks now);
-- quiet: in play, settled, no story step waiting, no cutscene. Pure.
function coop8_join_story_due(R, now, quiet)
    if R.role ~= "guest" or not quiet then return false end
    local last = R.story_ask_t
    return last == nil or now < last or now - last >= (R.story_every or STORY_ASK_EVERY)
end
-- A guest asks now: what the last answer left it behind on (R.host_flows against `mine`, our flows' nodes) decides
-- the time to the next ask: the same steps as at the last ask, twice as long (STORY_ASK_MAX at most); else
-- STORY_ASK_EVERY. Pure (on R).
function coop8_join_story_asked(R, now, mine)
    local behind = {}
    for name, hn in pairs(R.host_flows or {}) do
        local a, b = tonumber((mine or {})[name]), tonumber(hn)
        if a and b and a < b then behind[#behind + 1] = name .. " " .. a .. "<" .. b end
    end
    table.sort(behind)
    local sig = table.concat(behind, ",")
    if sig ~= "" and sig == R.story_behind then
        R.story_every = math.min(STORY_ASK_MAX, 2 * (R.story_every or STORY_ASK_EVERY))
    else
        R.story_every = STORY_ASK_EVERY
    end
    if sig ~= "" and sig ~= R.story_behind then log("behind the host on " .. sig .. ": asked for its story again") end
    R.story_behind, R.story_ask_t = sig, now
end
-- What holds a due ask (for the log: the first live run on the bots, 2026-12-05, asked 4 min after the host's step
-- instead of within 90 s, and nothing said why): the first of here / play / settled / pending (a number) / event that
-- stops it, in the order guest_step checks them; nil = nothing. Pure.
function coop8_join_story_hold(c)
    if not c.here then return "the host's game isn't sending" end
    if not c.play then return "not in play" end
    if not c.settled then return "settling after a load" end
    if (c.pending or 0) > 0 then return c.pending .. " story steps waiting" end
    if c.event then return "a scene is running" end
    return nil
end
-- What to log about a due ask (reason: coop8_join_story_hold's; nil = it goes now): each reason once, after
-- STORY_HOLD_NOTE s of waiting, and once that it is free again if anything was said. Called every frame while an ask
-- is due; a gap over STORY_HOLD_GAP s starts a new hold. Pure (on R).
function coop8_join_story_hold_note(R, now, reason)
    if R.story_hold_t and (now - R.story_hold_t > STORY_HOLD_GAP or now < R.story_hold_t) then
        R.story_hold_since, R.story_hold_said = nil, nil
    end
    R.story_hold_t = now
    if reason == nil then
        local said, since = R.story_hold_said, R.story_hold_since
        R.story_hold_since, R.story_hold_said = nil, nil
        if not said then return nil end
        return string.format("story check free again after %.0f s (held by: %s)", now - since, table.concat(said, ", "))
    end
    R.story_hold_since = R.story_hold_since or now
    if now - R.story_hold_since < STORY_HOLD_NOTE then return nil end
    R.story_hold_said = R.story_hold_said or {}
    for _, r in ipairs(R.story_hold_said) do if r == reason then return nil end end
    R.story_hold_said[#R.story_hold_said + 1] = reason
    return string.format("story check held %.0f s: %s", now - R.story_hold_since, reason)
end
-- here: the host's samples are arriving. Only once an ask is due by time is anything else looked at, and only as far
-- as needed (coop8_event_running scans the scene's event managers).
local function guest_step(now, here)
    if not coop8_join_story_due(J, now, true) then return end
    local c = { here = here }
    c.play = here and (coop8_in_play and coop8_in_play()) or false
    c.settled = c.play and not (coop8_settled and not coop8_settled(now)) or false
    c.pending = c.settled and (coop8_story_pending_count and coop8_story_pending_count() or 0) or 0
    c.event = (c.settled and c.pending == 0 and coop8_scene_holds and coop8_scene_holds(now)) or false
    local reason = coop8_join_story_hold(c)
    local note = coop8_join_story_hold_note(J, now, reason)
    if note then log(note) end
    if reason then return end
    coop8_join_story_asked(J, now, coop8_story_flows and coop8_story_flows() or {})
    if coop8_send_event then coop8_send_event("storyask", true) end
end

local last_t = nil
re.on_frame(function()
    if coop8_join_gen ~= GEN then return end
    local now = os.clock()
    local dt = last_t and math.min(now - last_t, 0.5) or 0
    last_t = now
    local ok, err = pcall(function()
        -- (the host's friend: any of them; a guest's: the host)
        local here = coop8_friend_pos and (coop8_friend_pos(now) ~= nil
            or (coop8_many_friends ~= nil and coop8_many_friends() and coop8_is_host_now() and coop8_any_friend(coop8_friend_pos, now) ~= nil))
        local playing = coop8_in_play and coop8_in_play()
        if here then
            J.gone_t = nil
            J.together = J.together + dt
            if J.together > TOGETHER_RESET then J.alone = 0 end
            if not J.role and J.together > 5 then pick_by_rank() end
        else
            -- the roles last through a short drop; after LEAVE_AFTER s the friend has left: whoever comes next
            -- is a guest of whoever is here
            J.gone_t = J.gone_t or now
            if J.role and now - J.gone_t > LEAVE_AFTER then
                log("the friend left (" .. tostring(J.role) .. ", " .. tostring(J.phase) .. ")")
                if J.role == "guest" or J.role == "joiner" then say("The host left: you're on your own") end
                J.role, J.phase, J.friend_apart = nil, nil, nil   -- (a forced role stays: the session, not the link, decides it)
            end
            J.together = 0
            if playing then J.alone = J.alone + dt end
        end
        if J.role == "joiner" and here then joiner_step(now) end
        if J.role == "guest" then guest_step(now, here) end
        -- the two versions differ (coop8_join_version_take): shown also with co-op messages off
        if J.note and now >= (J.note_t or 0) then say(J.note) J.msg_force, J.note = true, nil end
    end)
    if not ok then log("frame error: " .. tostring(err)) end
    pcall(function()
        if J.msg and now - J.msg_t < 6 and (coop8_ui_messages ~= false or J.msg_force) and draw and draw.text then
            draw.text(J.msg, 60, 150, 0xFFFFFFFF)
        end
    end)
end)
log("loaded (generation " .. GEN .. ")")
