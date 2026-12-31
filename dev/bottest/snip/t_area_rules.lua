-- t_area_rules.lua (dev test): the parts of the world the story loads (coop8_areas.lua): a friend's request, in this game
local bad = {}
local function want(name, got, expected) if got ~= expected then bad[#bad + 1] = name .. ": " .. tostring(got) .. " not " .. tostring(expected) end end
local HEAR, DUE = coop8_areas_hear, coop8_areas_off_due
if not HEAR or not DUE then return "FAIL coop8_areas_hear / coop8_areas_off_due missing" end
local s = { off = {}, ours = {} }
want("the friend's activation: at once", HEAR(s, "7", "a", 1, 10), "a")
want("the friend's load: at once", HEAR(s, "8", "l", 1, 10), "l")
want("the friend's unload waits", HEAR(s, "7", "u", 1, 11), nil)
want("it is kept", s.off["7"] and s.off["7"].kind, "u")
want("kept for that friend", s.off["7"] and s.off["7"].slot, 1)
want("asked for again: the wait is over", HEAR(s, "7", "a", 1, 12), "a")
want("nothing kept then", s.off["7"], nil)
-- our own story's word stands (review 2026-12-24)
s = { off = {}, ours = { ["1"] = "a", ["2"] = "u" } }
want("ours has it already", HEAR(s, "1", "a", 1, 10), nil)
want("ours has put it away: a friend behind us needs it, we don't", HEAR(s, "2", "a", 1, 10), nil)
want("the friend is past what we loaded: kept", HEAR(s, "1", "u", 1, 10) == nil and s.off["1"] ~= nil, true)
want("they load it again: ours stays, nothing kept", HEAR(s, "1", "a", 1, 11) == nil and s.off["1"] == nil, true)
want("ours put it away first: nothing to keep", HEAR(s, "2", "u", 1, 12) == nil and s.off["2"] == nil, true)
-- a part of a chapter we haven't reached waits for us
local AT, HELD = coop8_areas_arrive or function() return {} end, coop8_areas_hold or function() end
s = { off = {}, ours = {}, later = {} }
HELD(s, "Chapter2_2", "5", "a", 1) HELD(s, "Chapter2_2", "6", "a", 2) HELD(s, "Chapter2_2", "6", "u", 2) HELD(s, "Chapter2_3", "9", "a", 1)
local got = AT(s, "Chapter2_2", 20)
want("come there: what they loaded is asked for", #got == 1 and got[1].key == "5" and got[1].kind == "a", true)
want("what they put away waits for them", s.off["6"] and s.off["6"].slot, 2)
want("another chapter's waits on", s.later["Chapter2_3"] ~= nil and s.later["Chapter2_2"] == nil, true)
-- the chapter we stand in, read from the story's flows: they read empty for a frame now and then
local CH = coop8_areas_chapter or function() return "missing" end
local c = {}
want("the first word is taken", CH(c, "Chapter2_1"), true)
want("the same: nothing new", CH(c, "Chapter2_1"), false)
want("nothing read: the last stands", CH(c, nil) == false and c.chapter, "Chapter2_1")
want("another, once: not yet", CH(c, "Chapter2_2") == false and c.chapter, "Chapter2_1")
want("another, twice: there", CH(c, "Chapter2_2") == true and c.chapter, "Chapter2_2")
want("beside the friend", DUE(4.0, 0.5, false), true)
want("still far behind", DUE(60.0, 0.5, false), false)
want("a floor above", DUE(4.0, 6.0, false), false)
want("in a scene", DUE(4.0, 0.5, true), false)
want("no friend to be seen", DUE(nil, nil, false), false)
-- moved beside a friend whose room isn't loaded here (the game knows a room by its floor: none there, so it never comes)
local ST = coop8_areas_room or function() return "missing" end
local function see(t) local v = { lost = true, near = true, room = "R2", ours = "R1", here = false, over = "", scene = false } for k, x in pairs(t or {}) do v[k] = x end return v end
local r = {}
want("no ground: not in the first look", ST(r, see(), 10.0), nil)
want("half a second on: asked for", ST(r, see(), 10.6), "ask")
want("not here yet", ST(r, see({ over = "R2" }), 12.0), nil)
want("it is here: a second for its floor", ST(r, see({ over = "R2", here = true }), 13.0), nil)
want("then let go", ST(r, see({ over = "R2", here = true }), 14.1), "end")
want("our game knows it now: nothing", ST(r, see({ ours = "R2", here = true }), 14.4), nil)
for what, t in pairs({ ["on some ground"] = { lost = false }, ["not beside them"] = { near = false }, ["their room is here"] = { here = true },
    ["no such folder"] = { here = "none" }, ["a scene runs"] = { scene = true }, ["the game has a room of its own set"] = { over = "R9" }, ["room not known"] = { room = "none" } }) do
    local q = {}
    local v = see(t) if v.here == "none" then v.here = nil end if v.room == "none" then v.room = nil end
    ST(q, v, 10.0) want(what, ST(q, v, 11.0), nil)
end
-- a friend in a scene has no body to be seen here: where their game says they are counts then (bots 2026-12-30: moved to them for the scene, 8 s in nothing)
local BESIDE = coop8_areas_beside or function() return "missing" end
local me = { x = 0, y = 0, z = 0 }
want("their body beside us", BESIDE(me, { x = 3, y = 1, z = 0 }, nil), true)
want("no body: their word", BESIDE(me, nil, { px = 3, py = 1, pz = 0 }), true)
want("no body, far by their word", BESIDE(me, nil, { px = 30, py = 1, pz = 0 }), false)
want("no body, a floor above", BESIDE(me, nil, { px = 3, py = 4, pz = 0 }), false)
want("the body goes before the word", BESIDE(me, { x = 30, y = 0, z = 0 }, { px = 3, py = 0, pz = 0 }), false)
want("neither", BESIDE(me, nil, nil), false)
local q = {}
ST(q, see(), 10.0) ST(q, see(), 10.6)
want("never comes: let go after 15 s", ST(q, see({ over = "R2" }), 26.0), "end")
ST(q, see(), 26.3)
want("and not asked again at once", ST(q, see(), 27.0), nil)
q = {}
ST(q, see(), 10.0) ST(q, see(), 10.6)
want("the game set another meanwhile: left alone", ST(q, see({ over = "R9" }), 12.0), nil)
want("for good", ST(q, see({ over = "R9", here = true }), 40.0), nil)
return #bad == 0 and "PASS all" or ("FAIL " .. table.concat(bad, "; "))
