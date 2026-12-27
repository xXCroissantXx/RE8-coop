-- t_split_rules.lua (rule test, no game): split screen's marker, settings and save folder (coop8_split.lua)
local n, bad = 0, {}
local function eq(what, got, want) n = n + 1 if got ~= want then bad[#bad + 1] = what .. ": " .. tostring(got) .. " not " .. tostring(want) end end
if not coop8_split_marker then return "FAIL coop8_split.lua missing" end
-- the marker: which player this copy is
eq("player 1", coop8_split_marker("player=1"), 1) eq("player 2, line end", coop8_split_marker("player=2\r\n"), 2)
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
eq("own folder", coop8_split_may_write(1, "./win64_save_split1"), true) eq("own folder 2", coop8_split_may_write(2, "./win64_save_split2"), true)
for _, p in ipairs({ "./win64_save", "./win64_save_split1/", "./win64_save_split12", "win64_save_split1", "" }) do eq("may write " .. p, coop8_split_may_write(1, p), false) end
eq("the other's folder", coop8_split_may_write(2, "./win64_save_split1"), false) eq("not known", coop8_split_may_write(1, nil), false) eq("no player", coop8_split_may_write(nil, "./win64_save"), false)
-- a narrow half gets a wider camera: 65 degrees across at the game's usual 51.3 up and down, and a zoom stays one
local function near(what, got, want, by) n = n + 1 if type(got) ~= "number" or math.abs(got - want) > by then bad[#bad + 1] = what .. ": " .. tostring(got) .. " not " .. want end end
local fov = coop8_split_view_fov or function() end
near("top and bottom", fov(3.5556, 51.3212), 51.3212, 0) near("whole screen", fov(1.7778, 51.3212), 51.3212, 0) near("side by side", fov(0.8889, 51.3212), 71.25, 0.1)
local across = 2 * math.deg(math.atan(0.8889 * math.tan(math.rad((fov(0.8889, 51.3212) or 0) / 2)))) near("degrees across", across, 65, 0.1)
n = n + 1 if not (fov(0.8889, 25) and fov(0.8889, 25) > 25 and fov(0.8889, 25) < 40) then bad[#bad + 1] = "aiming: " .. tostring(fov(0.8889, 25)) end
near("never fisheye", fov(0.8889, 90), 90, 0) near("a very narrow window", fov(0.3, 51.3212), 85, 0.01)
if #bad > 0 then return "FAIL " .. #bad .. "/" .. n .. ": " .. table.concat(bad, "; ") end
return "PASS " .. n .. " checks"
