-- t_split_rules.lua (rule test, no game): split screen's marker, settings and save folder (coop8_split.lua)
local n, bad = 0, {}
local function eq(what, got, want) n = n + 1 if got ~= want then bad[#bad + 1] = what .. ": " .. tostring(got) .. " not " .. tostring(want) end end
if not coop8_split_marker then return "FAIL coop8_split.lua missing" end
-- the marker: which player this copy is
eq("player 1 has no copy", coop8_split_marker("player=1"), nil) eq("player 2, line end", coop8_split_marker("player=2\r\n"), 2)
for _, t in ipairs({ "player=3", "player=0", "", "player=12", "x player=1" }) do eq("marker '" .. t .. "'", coop8_split_marker(t), nil) end
eq("no marker", coop8_split_marker(nil), nil)
-- the launcher's settings
local function text(t) t = t or {}
    return "v=" .. (t.v or "1") .. "\r\nplayer=" .. (t.player or "2") .. "\r\nplayers=2\r\ninputs=" .. (t.inputs or "keyboard,pad") .. "\r\nfps=" .. (t.fps or "60")
        .. "\r\nlight=" .. (t.light or "0") .. "\r\nsound=" .. (t.sound or "p1") .. "\r\ntime=1000\r\nend=1\r\n"
end
local c = coop8_split_read(text(), 1029)
eq("read", type(c), "table") c = c or { inputs = {} }
eq("player", c.player, 2) eq("players", c.players, 2) eq("input 1", c.inputs[1], "keyboard") eq("input 2", c.inputs[2], "pad")
eq("fps", c.fps, 60) eq("light", c.light, false) eq("sound", c.sound, "p1")
eq("31 s old", coop8_split_read(text(), 1031), nil) eq("from the future", coop8_split_read(text(), 900), nil)
eq("another version", coop8_split_read(text({ v = "2" }), 1000), nil) eq("no text", coop8_split_read(nil, 1000), nil) eq("junk", coop8_split_read("{", 1000), nil)
eq("half written", coop8_split_read((text():gsub("end=1\r\n", "")), 1000), nil)
eq("an input it doesn't know", coop8_split_read(text({ inputs = "keyboard,mouse" }), 1000), nil) eq("two keyboards", coop8_split_read(text({ inputs = "keyboard,keyboard" }), 1000), nil)
eq("one input", coop8_split_read(text({ inputs = "pad" }), 1000), nil)
local f = coop8_split_read(text({ fps = "0", light = "1", sound = "both" }), 1000) or {}
eq("no frame limit is 60", f.fps, 60) eq("light on", f.light, true) eq("sound both", f.sound, "both")
eq("fps too high", (coop8_split_read(text({ fps = "500" }), 1000) or {}).fps, 120) eq("sound junk", (coop8_split_read(text({ sound = "x" }), 1000) or {}).sound, "p1")
-- the launcher closed while playing: what was taken stays; another player's file never counts
local good = { player = 2, fps = 60 }
eq("stale keeps", coop8_split_keep and coop8_split_keep(good, nil, 2), good) eq("new counts", coop8_split_keep and (coop8_split_keep(good, { player = 2, fps = 30 }, 2) or {}).fps, 30)
eq("another player's", coop8_split_keep and coop8_split_keep(good, { player = 1, fps = 30 }, 2), good) eq("nothing yet", coop8_split_keep and coop8_split_keep(nil, nil, 2), nil)
-- where this copy may save
eq("player 1's is the game's own", coop8_split_may_write(1, "./win64_save_split1"), false) eq("own folder 2", coop8_split_may_write(2, "./win64_save_split2"), true)
for _, p in ipairs({ "./win64_save", "./win64_save_split1/", "./win64_save_split12", "win64_save_split1", "" }) do eq("may write " .. p, coop8_split_may_write(2, p), false) end
eq("the other's folder", coop8_split_may_write(2, "./win64_save_split1"), false) eq("not known", coop8_split_may_write(1, nil), false) eq("no player", coop8_split_may_write(nil, "./win64_save"), false)
-- a narrow half gets a wider camera: 65 degrees across at the game's usual 51.3 up and down, and a zoom stays one
local function near(what, got, want, by) n = n + 1 if type(got) ~= "number" or math.abs(got - want) > by then bad[#bad + 1] = what .. ": " .. tostring(got) .. " not " .. want end end
local fov = coop8_split_view_fov or function() end
near("top and bottom", fov(3.5556, 51.3212), 51.3212, 0) near("whole screen", fov(1.7778, 51.3212), 51.3212, 0) near("side by side", fov(0.8889, 51.3212), 71.25, 0.1)
local across = 2 * math.deg(math.atan(0.8889 * math.tan(math.rad((fov(0.8889, 51.3212) or 0) / 2)))) near("degrees across", across, 65, 0.1)
n = n + 1 if not (fov(0.8889, 25) and fov(0.8889, 25) > 25 and fov(0.8889, 25) < 40) then bad[#bad + 1] = "aiming: " .. tostring(fov(0.8889, 25)) end
near("never fisheye", fov(0.8889, 90), 90, 0) near("a very narrow window", fov(0.3, 51.3212), 85, 0.01)
-- Player 1's own game (from the lobby, 2026-12-26): what it had before, written down and put back
local had = { window = 1, display = 180, view = 2, fps = 144.5, hdr = 1, texture = 5, shadow = 3, upscale = 0, place = "10,-20,1296,759,349110272" }
local btext, bread, back = coop8_split_before_text or function() return "" end, coop8_split_before_read or function() end, coop8_split_back_step or function() return {} end
local again = bread(btext(had)) or {}
for k, v in pairs(had) do eq("before, " .. k, again[k], v) end
eq("Windows line ends", (bread((btext(had):gsub("\n", "\r\n"))) or {}).display, 180)
for what, t in pairs({ nothing = "", half = btext(had):gsub("end=1\n", ""), other = btext(had):gsub("v=1", "v=2"), junk = "{", hole = btext(had):gsub("view=[^\n]*\n", "") }) do
    if type(coop8_split_before_read) == "function" then eq("before, " .. what, bread(t), nil) end end
eq("before, no file", bread(nil), nil)
local function names(l) local t = {} for _, o in ipairs(l) do t[#t + 1] = o[1] .. "=" .. tostring(o[2]) end return table.concat(t, " ") end
local half = { window = 0, display = 180, view = 0, fps = 60, hdr = 0, texture = 0, shadow = 0, upscale = 4 }
eq("behind another window: everything but full screen", names(back(half, had, false)), "view=2 fps=144.5 texture=5 shadow=3 upscale=0")
eq("in front", names(back(half, had, true)), "view=2 fps=144.5 texture=5 shadow=3 upscale=0 window=1")
local near1 = {} for k, v in pairs(had) do near1[k] = v end near1.hdr, near1.fps = 0, 144.6
eq("HDR once it is full screen", names(back(near1, had, true)), "hdr=1") eq("all as it was", names(back(had, had, false)), "")
near1.display = 2 near1.window = 0
eq("the full screen size first", names(back(near1, had, true)), "display=180 window=1")
local wind = {} for k, v in pairs(had) do wind[k] = v end wind.window, wind.hdr = 2, 0
eq("borderless needs no waiting", names(back(half, wind, false)), "view=2 fps=144.5 texture=5 shadow=3 upscale=0 window=2")
local win = {} for k, v in pairs(had) do win[k] = v end win.window, win.hdr = 0, 0
local moved = {} for k, v in pairs(win) do moved[k] = v end moved.place = "0,0,2560,720,335544320"
eq("a window goes where it was", names(back(moved, win, false)), "place=10,-20,1296,759,349110272") eq("and is there", names(back(win, win, false)), "")
eq("full screen has no place", names(back({ window = 1, display = 180, view = 2, fps = 144.5, hdr = 1, texture = 5, shadow = 3, upscale = 0, place = "0,0,2560,1440,1" }, had, true)), "")
win.place = "-" eq("place not known", names(back(moved, win, false)), "")
eq("no place in the note", (bread((btext(had):gsub("place=[^\n]*\n", ""))) or {}).place, "-")
-- on and off
local S, calls, files = coop8_split, {}, {}
if coop8_split_begin and coop8_split_end and S.io then
    local io, native = S.io, sdk.call_native_func
    local now_has = had
    S.io = { reading = function() local t = {} for k, v in pairs(now_has) do t[k] = v end return t end, read = function() return files.b end, write = function(t) files.b = t return true end }
    sdk.call_native_func = function(_, _, name, ...) calls[#calls + 1] = tostring(name) return native() end
    local set = { inputs = { "keyboard", "pad" }, fps = 60, light = true, sound = "p1" }
    eq("not on by itself", coop8_split_on(), false) eq("no player", coop8_split_player(), nil) eq("no settings", coop8_split_cfg(), nil)
    eq("on", coop8_split_begin(set), true) eq("it is", coop8_split_on(), true) eq("player 1", coop8_split_player(), 1) eq("their keys", coop8_split_keys(), true)
    eq("written down", (bread(files.b) or {}).display, 180)
    now_has = half
    eq("a second time", coop8_split_begin({ inputs = { "pad", "pad" }, fps = 30, light = false, sound = "both" }), true)
    eq("the first is kept", (bread(files.b) or {}).display and (bread(files.b) or {}).window, 1) eq("new settings", coop8_split_cfg().fps, 30) eq("controller now", coop8_split_keys(), false)
    coop8_split_end()
    eq("off", coop8_split_on(), false) eq("keys are everybody's", coop8_split_keys(), true) eq("the note stays until all is back", bread(files.b) ~= nil, true)
    eq("before it is back: on again", coop8_split_begin(set), true) eq("still the first", (bread(files.b) or {}).window, 1) coop8_split_end()
    for _, l in ipairs({ { "keyboard", "keyboard" }, { "pad" }, { "mouse", "pad" } }) do eq("inputs " .. table.concat(l, ","), coop8_split_begin({ inputs = l, fps = 60 }), false) end
    files.b = nil S.io.write = function() return false end
    eq("nothing can be written down", coop8_split_begin(set), false) eq("then not on", coop8_split_on(), false)
    for _, name in ipairs(calls) do if name:find("SaveMountPath") then bad[#bad + 1] = "player 1's game touched the save folder: " .. name end end
    eq("no hooks yet", coop8_split_pad_hook == nil and coop8_split_sound_hook == nil and coop8_split_save_hook == nil, true)
    S.io, sdk.call_native_func = io, native S.back = nil S.before = nil
else bad[#bad + 1] = "no coop8_split_begin / _end" end
-- Adding and removing player 2 (from the lobby): what is asked of the helper, and what its answers do
local step = coop8_split_step
if not step then bad[#bad + 1] = "no coop8_split_step" else
    local st, T = nil, 1000
    local function go(want, h, t) T = t or T if h then h.time = h.time or T end st = step(st, want, h, T) return st end
    local function ans(phase, msg, id) return { id = id or st.id, phase = phase, msg = msg or "" } end
    local OFF, ON = { on = false, press = 0 }, { on = true, press = 1, linked = true }
    go(OFF) eq("nothing asked", st.phase, "off") eq("no helper started", st.start, nil) eq("whole screen", st.half, false) eq("not linked", st.link, false)
    go({ on = false, press = 0, look = true }) eq("the page opens: the helper starts", st.start, true) eq("to look", st.ask, "look") local id = st.id
    go({ on = false, press = 0, look = true }) eq("once", st.start, nil) eq("one question", st.id, id)
    go({ on = false, press = 0, look = true }, ans("idle"), 1012) go({ on = false, press = 0, look = true }, ans("idle"), 1019) eq("it answers: not again", st.start, nil) eq("still that question", st.id, id)
    go(ON) eq("add", st.phase, "starting") eq("half the screen at once", st.half, true) eq("linked at once", st.link, true) eq("asked for", st.ask, "two") eq("a new question", st.id > id, true) eq("and the helper is started", st.start, true)
    id = st.id
    go(ON, ans("idle", "", id - 1)) eq("an answer to the question before", st.phase, "starting")
    go(ON, ans("failed", "old trouble", id - 1)) eq("also a bad one", st.phase, "starting")
    go(ON, ans("copying", "Making it")) eq("copying", st.phase, "starting") eq("says so", st.msg, "Making it")
    go(ON, ans("starting", "Opening")) eq("opening", st.msg, "Opening") eq("same question", st.id, id)
    go(ON, ans("running"), 1060) eq("running", st.phase, "on") eq("nothing to say", st.msg, nil) eq("half", st.half, true)
    go(ON, ans("closed", "Player 2's game has closed."), 1100) eq("closed", st.phase, "lost") eq("whole screen again", st.half, false) eq("the session stays", st.link, true) eq("why", st.msg, "Player 2's game has closed.")
    go(ON, ans("running")) eq("lost until asked", st.phase, "lost")
    go({ on = true, press = 2, linked = true }) eq("bring back", st.phase, "starting") eq("half again", st.half, true) eq("asked anew", st.id > id, true) id = st.id
    go({ on = true, press = 2, linked = true }, ans("running")) eq("back", st.phase, "on")
    go({ on = false, press = 3 }) eq("remove", st.phase, "off") eq("whole screen", st.half, false) eq("not linked any more", st.link, false) eq("the helper closes it", st.ask, "one") eq("new question", st.id > id, true)
    go({ on = false, press = 3 }, ans("closing")) eq("closing", st.done, false) go({ on = false, press = 3 }, ans("idle")) eq("closed: done", st.done, true)
    -- failing
    ON = { on = true, press = 4, linked = true } go(ON, nil, 2000) id = st.id
    go(ON, ans("failed", "Steam isn't running.")) eq("failed", st.phase, "failed") eq("its sentence", st.msg, "Steam isn't running.") eq("whole screen", st.half, false) eq("the session as before", st.link, false) eq("nothing is to be open", st.ask, "one")
    go(ON, ans("idle"), 2050) eq("the sentence stays", st.msg, "Steam isn't running.")
    go({ on = false, press = 4, look = true }, ans("idle"), 2051) eq("the page doesn't clear it", st.msg, "Steam isn't running.")
    -- bringing player 2 back fails: their seat stays, with the reason, until player 1 removes them (review 2026-12-26: both lines went)
    ON = { on = true, press = 14, linked = true } st = nil go(ON, nil, 2100) go(ON, ans("running"), 2110) go(ON, ans("closed", "Player 2's game has closed."), 2120)
    ON = { on = true, press = 15, linked = true } go(ON, nil, 2130) go(ON, ans("failed", "It closed again."), 2140) eq("a failed return: still lost", st.phase, "lost") eq("says why", st.msg, "It closed again.") eq("the seat is kept", st.link, true) eq("player 1 has the whole screen", st.half, false) eq("nothing is left open", st.ask, "one")
    go(ON, ans("idle"), 2150) eq("stays so", st.phase, "lost") ON = { on = true, press = 16, linked = true } go(ON, nil, 2160) eq("tried again", st.phase, "starting") go(ON, ans("running"), 2170) eq("back", st.phase, "on")
    go(ON, ans("failed", "x"), 2175) eq("fails while on: lost", st.phase, "lost") go({ on = false, press = 17 }, nil, 2180) eq("removed", st.phase, "off") ON = { on = true, press = 18, linked = true } go(ON, nil, 2190) go(ON, ans("failed", "y"), 2195) eq("a new player 2 that fails was never there", st.phase, "failed")
    -- full screen is taken back only when this game was seen in front twice in a row
    eq("in front once", coop8_split_front(nil, true), 1) eq("twice", coop8_split_front(1, true), 2) eq("away", coop8_split_front(2, false), 0)
    -- the helper silent
    ON = { on = true, press = 5, linked = true } st = nil go(ON, nil, 3000) local starts = st.start and 1 or 0
    for t = 3001, 3060 do go(ON, nil, t) if st.start then starts = starts + 1 end if st.phase == "failed" then break end end
    eq("started again three times", starts, 4) eq("then failed", st.phase, "failed") eq("after 40 s", T, 3040) eq("says so", (st.msg or ""):find("helper") ~= nil, true)
    ON = { on = true, press = 6, linked = true } go(ON, nil, 4000) go(ON, ans("running"), 4030) starts = 0
    local last = { id = st.id, phase = "running", msg = "", time = 4030 }
    for t = 4031, 4200 do go(ON, last, t) if st.start then starts = starts + 1 end end
    eq("gone while playing: both go on", st.phase, "on") eq("tried again, not all the time", starts >= 3 and starts <= 6, true)
    go(ON, ans("running"), 4201) starts = 0 for t = 4202, 4230 do go(ON, ans("running", "", nil), t) if st.start then starts = starts + 1 end end eq("answers again", starts, 0)
    -- removing with the helper gone: it's started, so that player 2's game does close
    go({ on = false, press = 7 }, nil, 5000) for t = 5001, 5011 do go({ on = false, press = 7 }, nil, t) if st.start then break end end eq("a helper to close it", st.start, true)
    -- the games' link refused
    ON = { on = true, press = 8, linked = false } go(ON, nil, 6000) go(ON, ans("copying"), 6004) eq("a moment for the link", st.phase, "starting")
    go(ON, ans("copying"), 6006) eq("no link: failed", st.phase, "failed") eq("half no more", st.half, false)
end
-- what is written for it, and read
if coop8_split_want_text then
    local w = coop8_split_want_text({ ask = "two", id = 12 }, { inputs = { "pad", "keyboard" }, screen = "side", fps = 90, light = true }, true)
    eq("want", w, "v=1\nwant=two\nhalf=1\nshow=0\ninputs=pad,keyboard\nlayout=side\nfps=90\nlight=1\nid=12\nend=1\n")
    local back = coop8_split_want_read(w) or {} eq("read again", back.ask, "two") eq("its number", back.id, 12) eq("its inputs", back.cfg and back.cfg.inputs[1], "pad") eq("its frame rate", back.cfg and back.cfg.fps, 90)
    eq("half of it", coop8_split_want_read(w:sub(1, 40)), nil) eq("none", coop8_split_want_read(nil), nil)
    local h = coop8_split_helper_read("v=1\nid=12\nphase=copying\nmsg=Making it: a=b\nmonitors=2\ngame=5\nroom=10\ntime=1000\nend=1\n") or {}
    eq("helper", h.phase, "copying") eq("words with a =", h.msg, "Making it: a=b") eq("monitors", h.monitors, 2) eq("room", h.room, 10) eq("half written", coop8_split_helper_read("v=1\nid=12\nphase=copying\n"), nil)
else bad[#bad + 1] = "no coop8_split_want_text" end
-- the choices: one keyboard, and only what there is
if coop8_split_choose then
    local c = { one = "keyboard", two = "pad", screen = "stacked", fps = 60, light = false }
    local function ch(k, monitors) return coop8_split_choose(c, k, monitors or 1) end
    eq("player 1 to a controller", ch("one").one, "pad") eq("player 2 keeps theirs", ch("one").two, "pad") eq("player 2 to the keyboard", ch("two").two, "keyboard") eq("so player 1 to a controller", ch("two").one, "pad")
    eq("side by side", ch("screen").screen, "side") c.screen = "side" eq("one monitor: round again", ch("screen").screen, "stacked") eq("two: one each", ch("screen", 2).screen, "monitors")
    c.screen = "monitors" eq("and round", ch("screen", 2).screen, "stacked")
    local seen = {} for _ = 1, 4 do c = ch("fps") seen[#seen + 1] = c.fps end eq("frame rates", table.concat(seen, ","), "90,120,30,60") eq("lighter", ch("light").light, true)
else bad[#bad + 1] = "no coop8_split_choose" end
-- What the screen shows (owner 2026-12-26: split only while both play; menus, loading and shared scenes on the whole of it): 0 split, 1 or 2 that game
if coop8_split_screen then
    local W = coop8_split_screen
    for _, t in ipairs({ { "both play", "play", "play", 0 }, { "player 1 plays, player 2 in a scene of their own", "play", "scene", 0 }, { "the other way round", "scene", "play", 0 },
        { "a scene both are in", "scene", "scene", 1 }, { "a scene, player 2 still loading", "scene", "load", 1 }, { "both at the menu", "menu", "menu", 1 }, { "both loading", "load", "load", 1 },
        { "player 2's game is opening", "menu", nil, 1 }, { "nothing known yet", nil, nil, 1 }, { "player 2 comes back into play", "play", "load", 1 }, { "player 2 at the menu while player 1 plays", "play", "menu", 1 },
        { "a question there, while player 1 plays", "play", "ask", 0 }, { "player 1 at the menu, player 2 plays", "menu", "play", 0 }, { "player 1 loads, player 2 plays", "load", "play", 0 },
        { "player 2's game asks something at the menu", "menu", "ask", 2 }, { "and while loading", "load", "ask", 2 }, { "both ask: player 1 first", "ask", "ask", 1 },
        -- (review 2026-12-26: player 2 sat unseen and unheard at their menu while player 1 played)
        { "a question there, while player 1 watches a scene", "scene", "ask", 0 }, { "player 2 left at the menu while player 1 plays", "play", "wait", 0 }, { "and while player 1 watches a scene", "scene", "wait", 0 },
        { "player 1 went to the menu, player 2 in a scene", "menu", "scene", 0 }, { "player 1 loads the next part, player 2 in a scene", "load", "scene", 1 }, { "left there, player 1 back at the menu", "menu", "wait", 1 } }) do
        eq("screen: " .. t[1], W(t[2], t[3], false), t[4])
    end
    eq("player 2 picks their character", W("menu", "menu", true), 2) eq("their boxes too", W("menu", "ask", true), 2) eq("not over a start", W("load", "menu", true), 1) eq("not in play", W("play", "play", true), 0)
    eq("player 1 took the screen back from a question", W("menu", "ask", false, true), 1) eq("picking goes on", W("menu", "ask", true, true), 2) eq("in play the question is in their half", W("play", "ask", false, true), 0)
    -- it settles first: a step of a quarter of a second or two between two scenes changes nothing
    local st = coop8_split_settle(nil, 1, 100) eq("at once the first time", st.v, 1)
    st = coop8_split_settle(st, 0, 100.1) eq("not yet split", st.v, 1) st = coop8_split_settle(st, 1, 100.4) st = coop8_split_settle(st, 0, 100.6) eq("the wait starts again", st.v, 1)
    st = coop8_split_settle(st, 0, 101.3) eq("one game's film begins 0.6 s after the other's: no flash of two halves", st.v, 1)
    st = coop8_split_settle(st, 0, 101.7) eq("split", st.v, 0) st = coop8_split_settle(st, 1, 101.8) eq("a moment", st.v, 0) st = coop8_split_settle(st, 1, 102.0) eq("whole", st.v, 1)
    st = coop8_split_settle(st, 2, 102.1) eq("from one game to the other: a moment too", st.v, 1) st = coop8_split_settle(st, 2, 102.4) eq("the other", st.v, 2)
    -- a game that isn't on the screen doesn't hear its player, not in a scene either (there "skip" is a menu they couldn't see)
    local D = coop8_split_deaf
    eq("split: both heard", D(1, 0) or D(2, 0), false) eq("player 2 unseen", D(2, 1), true) eq("player 1 heard", D(1, 1), false) eq("the other way round", D(1, 2), true) eq("player 2 on the screen", D(2, 2), false) eq("nothing known: heard", D(2, nil), false)
    -- where a game stands, from what can be seen in it. What can't be told is play: then it is on the screen
    local function at(o) o.now = o.now or 100 o.born = o.born or 0 if o.seen == nil then o.seen = o.last ~= nil end return coop8_split_at(o) end
    eq("in play", at({ play = true }), "play") eq("a scene", at({ play = true, scene = true }), "scene") eq("a scene, the player not placed yet", at({ scene = true }), "scene") eq("the main menu", at({ menu = true }), "menu")
    eq("something over it", at({ menu = true, over = true }), "ask") eq("a load begins there", at({ menu = true, over = true, loading = true }), "load") eq("the title", at({ title = true }), "load") eq("loading", at({ loading = true, last = "play", last_t = 99 }), "load")
    eq("between two: as it was", at({ last = "load", last_t = 98 }), "load") eq("for long: play", at({ last = "load", last_t = 96 }), "play") eq("the game over screen", at({ last = "play", last_t = 50 }), "play")
    eq("just opened", at({ now = 10 }), "load") eq("its logos, a load before them", at({ now = 20, last = "load", last_t = 5, seen = false }), "load") eq("a slow PC", at({ now = 50 }), "load") eq("a very slow PC", at({ now = 170 }), "load") eq("opened, and something else is there", at({ now = 190 }), "ask") eq("the scene over the menu's own room", at({ menu = true, scene = true }), "menu")
    eq("a question of the mod's own there", at({ menu = true, ask = true }), "ask") eq("their game follows player 1's", at({ menu = true, busy = true }), "load") eq("nothing under way there, player 1 plays", at({ menu = true, alone = true }), "wait")
    eq("a question comes first", at({ menu = true, ask = true, busy = true, alone = true }), "ask") eq("under way", at({ menu = true, busy = true, alone = true }), "load")
    -- a film over the whole picture (a new game's opening, 2 minutes) is a scene; the logos and a film picked in the menu aren't
    eq("a film", at({ play = true, film = true, seen = true }), "scene") eq("before the player is there", at({ film = true, seen = true }), "scene") eq("the logos", at({ now = 20, film = true, seen = false }), "load") eq("picked in the menu", at({ menu = true, over = true, film = true }), "ask") eq("behind the title", at({ title = true, film = true, seen = true }), "load") eq("a load after it", at({ loading = true, film = true, seen = true }), "load")
    -- The Mercenaries ends in the game's Bonuses list, in both games: player 2's closes by itself while unseen, nothing else does
    eq("the Bonuses list", coop8_split_closes(1, "GUIBonusMenuGE"), true) eq("they opened it themselves", coop8_split_closes(2, "GUIBonusMenuGE") or coop8_split_closes(0, "GUIBonusMenuGE"), false) eq("a message box", coop8_split_closes(1, "GUIDialog"), false) eq("nothing there", coop8_split_closes(1, false), false)
    -- left at the menu: at once after they played (they went there themselves), else when nothing has begun for 8 s
    local L = coop8_split_left
    eq("just back at the menu, not in yet", L(false, 100, 105), false) eq("nothing begins", L(false, 100, 108.1), true) eq("they went there themselves", L(true, 100, 100), true) eq("player 1 doesn't play", L(true, nil, 100), false)
    -- player 1 can always take the screen back, and player 2's picture says how
    eq("how, a keyboard", coop8_split_says(2, "ok", { inputs = { "keyboard", "pad" } }, "have", nil, 9, true)[1], "Player 1: Esc brings your own screen back") eq("a controller", coop8_split_says(2, "ok", { inputs = { "pad", "pad" } }, "have", 1, 9, true)[1], "Player 1: B brings your own screen back")
    eq("not in their half", #coop8_split_says(2, "ok", { inputs = { "keyboard", "pad" } }, "have", nil, 9, false), 0) eq("after the controller's line", coop8_split_says(2, "ok", { inputs = { "keyboard", "pad" } }, "ask", nil, 9, true)[2], "Player 1: Esc brings your own screen back")
    -- player 2's controller is asked for on player 1's screen while theirs isn't seen
    local cfg = { inputs = { "keyboard", "pad" } }
    eq("asked for on player 1's", coop8_split_says(1, "off", cfg, "none", nil, 9, true)[1], "Player 2: press any button on your controller") eq("not when it isn't missing", #coop8_split_says(1, "off", cfg, "none", nil, 9, false), 0)
    eq("player 1's own first", coop8_split_says(1, "off", { inputs = { "pad", "pad" } }, "ask", nil, 9, true)[1], "Player 1: press any button on your controller")
    -- the word between the games
    local a, b = coop8_split_scr_take(coop8_split_scr_word("menu", 1)) eq("its state", a, "menu") eq("what shows", b, 1)
    a, b = coop8_split_scr_take(coop8_split_scr_word("play", 3)) eq("a monitor each", b, 3)
    a, b = coop8_split_scr_take(coop8_split_scr_word("scene", nil)) eq("player 2's word", a, "scene") eq("says no screen", b, nil) eq("no word", coop8_split_scr_take(nil), nil) eq("not one", coop8_split_scr_take("x y z"), nil)
    -- player 2 picks: from the line until their Ready
    local o = coop8_split_own(nil, "ask", true, 10) eq("asked", o ~= nil, true) o = coop8_split_own(o, nil, true, 11) eq("their old Ready doesn't count", o ~= nil, true)
    o = coop8_split_own(o, nil, false, 12) eq("picking", o ~= nil, true) eq("Ready: done", coop8_split_own(o, nil, true, 13), nil) eq("player 1 takes the screen back", coop8_split_own(o, "back", false, 13), nil)
    eq("player 2's game never heard of it", coop8_split_own(coop8_split_own(nil, "ask", true, 10), nil, true, 16), nil) eq("not asked", coop8_split_own(nil, nil, false, 10), nil)
    local w = coop8_split_want_text({ ask = "two", id = 12 }, { inputs = { "pad", "keyboard" }, screen = "side", fps = 90 }, true, 2) eq("the helper is told", w:find("\nshow=2\n") ~= nil, true) eq("and read again", coop8_split_want_read(w).show, 2)
else bad[#bad + 1] = "no coop8_split_screen" end
if #bad > 0 then return "FAIL " .. #bad .. "/" .. n .. ": " .. table.concat(bad, "; ") end
return "PASS " .. n .. " checks"
