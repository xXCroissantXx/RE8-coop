-- t_scene_free.lua (dev test, pure): a scene that can't be skipped and leaves our player free (Rose asleep in her crib, c10e050_01/02 in turns for
-- good; the Duke talking) holds neither the friend's story steps nor their scenes here (t_crib.py, 2026-12-24)
local f = coop8_story_scene_free
if not f then return "FAIL coop8_story_scene_free missing" end
local out, bad = {}, 0
local function want(what, got, w) if got ~= w then bad = bad + 1 end out[#out + 1] = (got == w and "PASS " or "FAIL ") .. what .. ": " .. tostring(got) end
local w = {}
want("it has just begun", f(w, 100, { "c10e050_01" }, false, false), false)
want("2 s on", f(w, 102, { "c10e050_01" }, false, false), false)
want("3.5 s on", f(w, 103.5, { "c10e050_01" }, false, false), true)
want("the loop's other half: a scene that has just begun", f(w, 104, { "c10e050_02" }, false, false), false)
want("... 3.5 s on", f(w, 107.5, { "c10e050_02" }, false, false), true)
want("our player is in one now", f(w, 108, { "c10e050_02", "c10e200_01" }, false, true), false)
want("just out of it", f(w, 109, { "c10e050_02" }, false, false), false)
want("... for 3.5 s", f(w, 112.5, { "c10e050_02" }, false, false), true)
want("one that can be skipped is a cutscene", f(w, 113, { "c10e200_01" }, true, false), false)
w = {}
f(w, 200, { "c21e400_01 x" }, false, false)
want("the truck is played in, whatever the body says", f(w, 205, { "c21e400_01 x" }, false, false), false)
w = {}
f(w, 300, { "c10e050_01" }, false, false)
want("nobody asked for a while: counted anew", f(w, 400, { "c10e050_01" }, false, false), false)
want("no names known", f({ t = 0, seen = 9, names = "" }, 10, {}, false, false), true)
return (bad == 0 and "PASS all" or ("FAIL " .. bad)) .. "\n" .. table.concat(out, "\n")
