-- t_hostworld_rules.lua (dev test, pure): the decisions of coop8_hostworld.lua (the guest loads the host's world).
local refuse, wait, at_load, whose = coop8_hostworld_refuse, coop8_hostworld_wait, coop8_hostworld_at_load, coop8_hostworld_whose_bag
if not (refuse and wait and at_load and whose) then return "FAIL coop8_hostworld's rules missing" end
local out, bad = {}, 0
local function check(what, got, want)
    local ok = got == want
    if not ok then bad = bad + 1 end
    out[#out + 1] = (ok and "ok   " or "BAD  ") .. what .. ": " .. tostring(got)
end
-- (a party: only the host's game answers, never another guest's)
check("a guest in its own world", refuse({ play = true, settled = true, role = "guest" }), "guest")
check("a joiner", refuse({ play = true, settled = true, role = "joiner" }), "guest")
check("the host", refuse({ play = true, settled = true, role = "host" }), nil)
-- the host: may its world be taken now?
check("playing: yes", refuse({ play = true, settled = true }), nil)
check("loading", refuse({ play = false }), "loading")
check("just loaded", refuse({ play = true, settled = false }), "loading")
check("in a scene", refuse({ play = true, settled = true, scene = true }), "scene")
check("another format", refuse({ play = true, settled = true, other = true }), "version")
check("in somebody else's world: not passed on", refuse({ play = true, settled = true, borrowed = true }), "guest")
-- the guest waiting: "ask" / "take" / "retry" (a new ask) / "give up", why / nil (wait)
local function w(q, st, now) return (wait(q, st, now)) end
local function why(q, st, now) return (select(2, wait(q, st, now))) end
local Q = { stamp = 7, t = 100 }
check("asks at once", w(Q, {}, 100), "ask")
Q.ask_t = 100
check("then waits", w(Q, {}, 102), nil)
check("asks again after 5 s", w(Q, {}, 105.5), "ask")
Q.ask_t = 114
check("no answer at all: gives up after 15 s", w(Q, {}, 116), "give up")
check("  and says so", why(Q, {}, 116), "no answer")
check("something coming in: waits", w(Q, { id = 7, state = "going", n = 3 }, 116), nil)
check("another world's parts don't count", w(Q, { id = 6, state = "ready", n = 3 }, 116), "give up")
check("ready: takes it", w(Q, { id = 7, state = "ready", n = 60 }, 116), "take")
check("not readable: asks anew", w(Q, { id = 7, state = "bad", n = 60 }, 116), "retry")
Q.moved_t, Q.n = 110, 30
check("stuck halfway for 20 s: asks anew", w(Q, { id = 7, state = "going", n = 30 }, 131), "retry")
check("too long altogether", w({ stamp = 7, t = 100, ask_t = 198, moved_t = 198, n = 1 }, { id = 7, state = "going", n = 1 }, 200), "give up")
check("a busy host is asked again in a moment", w({ stamp = 7, t = 100, busy = "scene", busy_t = 120, ask_t = 119 }, {}, 122), nil)
check("  5 s later", w({ stamp = 7, t = 100, busy = "scene", busy_t = 120, ask_t = 119 }, {}, 125.5), "retry")
check("  a minute is enough", w({ stamp = 7, t = 100, busy = "scene", busy_t = 158, ask_t = 157 }, {}, 161), "give up")
check("  a host that can't: at once", w({ stamp = 7, t = 100, busy = "guest", busy_t = 101, ask_t = 100 }, {}, 101.1), "give up")
check("the clock went back: no give up", w({ stamp = 7, t = 100, ask_t = 100 }, {}, 50), "ask")
check("never readable: gives up after 3 more", w({ stamp = 7, t = 100, tries = 3 }, { id = 7, state = "bad", n = 60 }, 116), "give up")
check("stalls over and over: gives up", w({ stamp = 7, t = 100, since = 170, tries = 3, moved_t = 171, n = 30 }, { id = 7, state = "going", n = 30 }, 200), "give up")
check("loading for long, then a scene: the scene's own minute", w({ stamp = 7, t = 100, busy = "scene", busy_t = 181, busy_from = 180 }, {}, 190), "retry")
check("  and no more than 4 minutes in all", w({ stamp = 7, t = 100, busy = "scene", busy_t = 341, busy_from = 340 }, {}, 350), "give up")
check("a host in the DLC", refuse({ play = true, settled = true, mode = true }), "mode")
-- a world without these records has no place or story: not used
local missing, refill = coop8_hostworld_missing, coop8_hostworld_refill
if not (missing and refill) then check("coop8_hostworld_missing / _refill", "missing", "there") else
    local all = { ["app.LevelFlowManager.SaveDataClass"] = 1, ["app.SceneTransitionManager.SaveDataClass"] = 1, ["app.PlayerInfo_SaveSection"] = 1 }
    check("a whole world", missing(all), nil)
    all["app.LevelFlowManager.SaveDataClass"] = nil
    check("no story record", missing(all), "app.LevelFlowManager.SaveDataClass")
    -- the loaded list: all of the new records, or the old ones again; and said when not even that
    local function list(items, fail, always)
        local l = { t = items, n = 0 }
        function l:call(m, x)
            if m == "get_Count" then return #self.t end
            if m == "get_Item" then return self.t[x + 1] end
            if m == "Clear" then self.t = {} return end
            self.n = self.n + 1
            if self.n == fail or (always and fail and self.n > fail) then error("full") end
            self.t[#self.t + 1] = x
        end
        return l
    end
    local l = list({ "a", "b" })
    check("filled anew", tostring(refill(l, { "x", "y", "z" })) .. table.concat(l.t), "truexyz")
    l = list({ "a", "b" }, 2)
    local ok, lost = refill(l, { "x", "y", "z" })
    check("an error halfway: the old ones again", tostring(ok) .. tostring(lost) .. table.concat(l.t), "falsefalseab")
    l = list({ "a", "b" }, 2, true)
    ok, lost = refill(l, { "x", "y", "z" })
    check("not even that: said", tostring(ok) .. tostring(lost), "falsetrue")
end
-- a load is about to be applied: "swap" in the host's world, or "own"
check("a plain load: own", at_load({}, 100), "own")
check("asked for: swap", at_load({ arm_t = 90, world = true }, 100), "swap")
check("asked for long ago: own", at_load({ arm_t = 90, world = true }, 300), "own")
check("asked for, but no world here: own", at_load({ arm_t = 90 }, 100), "own")
check("a Restart in the host's world: the host's world again", at_load({ borrowed = true, retry_t = 95, world = true }, 100), "swap")
check("a Restart in the own world: own", at_load({ retry_t = 95, world = true }, 100), "own")
check("a load picked in the host's world: own", at_load({ borrowed = true, world = true }, 100), "own")
check("a Restart long before: own", at_load({ borrowed = true, retry_t = 10, world = true }, 300), "own")
-- whose bag: the guest's, unless the host plays someone else (Chris has a bag of his own)
check("the same bag: mine", whose(11, 11), "mine")
check("another bag: the host's", whose(11, 22), "host")
check("no bag read: the host's", whose(nil, 22), "host")
-- the text that came: ours, whole, of this format. A world early in the game is a small one (Chapter 1: 74 records, 2026-12-15)
do
    local parcel = coop8_hostworld_parcel or function() return "no coop8_hostworld_parcel" end
    local function came(head, first, last) return (first or "world 7\n") .. head .. "\n=\nN" .. (last or "\nend 7\n") end
    check("a big world", parcel(came("coop8world 1 1451 42626"), 7), "coop8world 1 1451 42626\n=\nN")
    check("Chapter 1's small world", parcel(came("coop8world 1 74 17544"), 7), "coop8world 1 74 17544\n=\nN")
    check("  how many records", select(2, parcel(came("coop8world 1 74 17544"), 7)), 74)
    check("no records: no", parcel(came("coop8world 1 0 0"), 7), nil)
    check("another format: no", parcel(came("coop8world 2 1451 42626"), 7), nil)
    check("another one's: no", parcel(came("coop8world 1 1451 42626", "world 8\n"), 7), nil)
    check("cut off: no", parcel(came("coop8world 1 1451 42626", nil, "\n"), 7), nil)
    check("nothing: no", parcel("", 7), nil)
end
out[#out + 1] = (bad == 0 and "PASS" or "FAIL " .. bad .. " wrong")
return (bad == 0 and "PASS " or "FAIL ") .. "t_hostworld_rules\n" .. table.concat(out, "\n")
