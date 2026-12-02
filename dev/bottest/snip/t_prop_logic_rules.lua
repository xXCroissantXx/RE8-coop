-- t_prop_logic_rules.lua (dev test, pure): a prop's logic state - its via.behaviortree.BehaviorTree beside its motion
-- tree, the one that offers "Open" - is shared only at rest (End, InteractCheck_<...>), only after our own player's
-- interaction with it, and not when its event carried our player off (a passage, each player's own); the friend's is
-- taken only onto a prop at rest here (playtest 2026-11-30: a closet the owner opened showed open for the friend, who
-- still had to open it again).
local rest, decide, accept = coop8_gimmicks_logic_rest, coop8_gimmicks_logic_decide, coop8_gimmicks_logic_accept
if not (rest and decide and accept) then return "FAIL coop8_gimmicks_logic_rest / _decide / _accept missing" end
local out, bad = {}, 0
local function check(what, got, want)
    if got ~= want then bad = bad + 1 end
    out[#out + 1] = string.format("%s %s: %s (want %s)", got == want and "PASS" or "FAIL", what, tostring(got), tostring(want))
end
-- at rest: End, InteractCheck_<...>; not the untouched start, not an event, nothing else
check("End", rest("End"), true)
check("InteractCheck_Opened", rest("InteractCheck_Opened"), true)
check("InteractCheck_Closed", rest("InteractCheck_Closed"), true)
check("InteractCheck (untouched)", rest("InteractCheck"), false)
check("InteractCheck_ (no name)", rest("InteractCheck_"), false)
check("Event", rest("Event"), false)
check("EndEvent", rest("EndEvent"), false)
check("End2 (a passage's)", rest("End2"), false)
check("Text", rest("Text"), false)
check("nil", rest(nil), false)
-- the sender: act = our player's interaction with this prop { t, x, y, z, from } (x, y, z: where the prop's event
-- first had our player; from: the prop's state when the game confirmed our press)
local act = { t = 100, x = 0, y = 0, z = 0 }
check("no interaction of ours", decide(nil, "End", false, 0, 0, 0, 101), "no")
check("our player still in its event", decide(act, "End", true, 0, 0, 0, 101), "wait")
check("event over, the prop not at rest yet", decide(act, "Event", false, 0, 0, 0, 101), "wait")
check("at rest, our player where it began", decide(act, "InteractCheck_Opened", false, 0.4, 0, 0.3, 101), "send")
check("at rest, our player carried 2 m (a passage)", decide(act, "End", false, 2.0, 0, 0, 101), "passage")
check("never came to rest in 60 s", decide(act, "Event", false, 0, 0, 0, 161), "drop")
-- an interaction the game confirmed (OnSuccessInteract) from a rest state: not until the prop has left it (a drawer
-- open, InteractCheck_Opened, being shut: its state at the press isn't the outcome)
local press = { t = 100, x = 0, y = 0, z = 0, from = "InteractCheck_Opened" }
check("pressed, the prop not moved yet", decide(press, "InteractCheck_Opened", false, 0, 0, 0, 100.2), "wait")
check("pressed, the drawer shut", decide(press, "InteractCheck_Closed", false, 0, 0, 0, 101), "send")
-- no event played on our player (a drawer's shut): walking off meanwhile isn't a passage
check("pressed, no event, our player walked off", decide({ t = 100, from = "InteractCheck_Opened" }, "InteractCheck_Closed", false, 5, 0, 0, 101), "send")
-- a passage is where the prop's event took our player, not where our player is when we look: running on right after
-- a kick or a closet isn't one (review 2026-12-02: the look comes up to half a second after the event lets go).
-- track(act, jacked, x, y, z): one look at our player - while the event has it, where it first and last was
local track = coop8_gimmicks_logic_track
if not track then bad = bad + 1 out[#out + 1] = "FAIL coop8_gimmicks_logic_track missing" else
    local run = { t = 100, from = "InteractCheck" }
    track(run, true, 0, 0, 0) track(run, true, 0.4, 0, 0.2) track(run, false, 3.0, 0, 0)
    check("event over, our player ran on 3 m", decide(run, "End", false, 3.0, 0, 0, 101), "send")
    local through = { t = 100, from = "InteractCheck" }
    track(through, true, 0, 0, 0) track(through, true, 2.2, 0, 0) track(through, false, 2.4, 0, 0)
    check("carried 2.2 m through", decide(through, "End", false, 2.4, 0, 0, 101), "passage")
    local none = { t = 100, from = "InteractCheck_Opened" }
    track(none, false, 5, 0, 0)
    check("no event, walked off", decide(none, "InteractCheck_Closed", false, 5, 0, 0, 101), "send")
end
-- (which prop our jack's controller belongs to: t_jack_prop, in game)
-- the receiver: ours, the friend's
check("friend's End onto ours untouched", accept("InteractCheck", "End"), "apply")
check("friend's Opened onto ours closed again", accept("InteractCheck_Closed", "InteractCheck_Opened"), "apply")
check("friend's event state", accept("InteractCheck", "Event"), "refuse")
check("friend's untouched start", accept("End", "InteractCheck"), "refuse")
check("ours in its event (our player at it)", accept("Event", "End"), "busy")
check("ours mid-way, not at rest", accept("Text", "End"), "busy")
check("the same", accept("End", "End"), "same")
return (bad == 0 and "PASS all" or ("FAIL " .. bad)) .. "\n" .. table.concat(out, "\n")
