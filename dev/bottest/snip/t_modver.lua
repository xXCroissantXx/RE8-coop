-- t_modver.lua (rule test, any copy, audit 2026-12-18): the two games tell each other their mod version, and a player
-- is told plainly when they differ. Before, nothing compared them: CoopNet's own version has said 0.80 since v0.4.1,
-- and two different versions just played on, each wondering why things didn't arrive.
--   * "modver <version>" goes out right before every hello (coop8_ghost.lua), also from a game that is joining;
--   * a hello with a modver before it: the same version says nothing, another one says both versions;
--   * a hello with none (the friend's version is from before this): "an older version";
--   * the line is said once per finding, a few seconds after the hello (the join's own message comes first).
local J = coop8_join_state
if not (J and coop8_join_allows) then return "FAIL: coop8_join missing" end
if not (coop8_join_version_note and coop8_join_version_take) then return "FAIL no version check (coop8_join_version_note / _take missing)" end
local bad = {}
local function ok(c, what) if not c then bad[#bad + 1] = what end end
ok(type(coop8_version) == "string" and coop8_version:match("^%d+%.%d+%.%d+$") ~= nil, "coop8_version isn't the mod's version: " .. tostring(coop8_version))
-- the rule
ok(coop8_join_version_note("0.5.17", "0.5.17") == nil, "the same version says something")
local n = coop8_join_version_note("0.5.17", "0.5.20")
ok(n and n:find("0.5.17", 1, true) and n:find("0.5.20", 1, true), "another version: " .. tostring(n))
n = coop8_join_version_note("0.5.17", nil)
ok(n and n:find("older", 1, true) and n:find("0.5.17", 1, true), "no version from the friend: " .. tostring(n))
ok(coop8_join_version_note(nil, "0.5.20") == nil, "our own version unknown: says something")
-- a joiner sends it
local saved = { role = J.role, ver = J.ver, said = J.ver_said, note = J.note, note_t = J.note_t, msg = J.msg, msg_t = J.msg_t, force = J.msg_force }
J.role = "joiner"
ok(coop8_join_allows("modver 0.5.17") == true, "a joining game holds its version back")
J.role = saved.role
-- the friend's lines, as they come
local mine = coop8_version or "?"
local function fresh() J.ver, J.ver_said, J.note, J.note_t = nil, nil, nil, nil end
fresh()
coop8_join_version_take("modver " .. mine) coop8_join_version_take("hello 12")
ok(J.note == nil, "the same version: a line is due: " .. tostring(J.note))
coop8_join_version_take("modver 9.9.9") coop8_join_version_take("hello 12")
ok(J.note and J.note:find("9.9.9", 1, true) and J.note_t and J.note_t > os.clock(), "another version: no line due a little later: " .. tostring(J.note))
local first = J.note
J.note = nil
coop8_join_version_take("modver 9.9.9") coop8_join_version_take("hello")
ok(J.note == nil, "said a second time for the same finding")
coop8_join_version_take("hello 3")                       -- no modver since the last hello: an older version
ok(J.note and J.note:find("older", 1, true), "a hello with no version before it: " .. tostring(J.note))
J.note = nil
coop8_join_version_take("door x 1 1 0 0 0") coop8_join_version_take("modver") coop8_join_version_take("modver a b")
ok(J.note == nil and J.ver == nil, "other lines / a malformed modver taken as a version")
fresh()
coop8_join_version_take("modver <COLOR FF0000>1.0") coop8_join_version_take("hello 1")
ok(J.note == nil or not J.note:find("<", 1, true), "the friend's text goes to the screen as it came: " .. tostring(J.note))
J.ver, J.ver_said, J.note, J.note_t, J.msg, J.msg_t, J.msg_force = saved.ver, saved.said, saved.note, saved.note_t, saved.msg, saved.msg_t, saved.force
return #bad == 0 and ("PASS the versions are compared at every hello (" .. tostring(first) .. ")") or ("FAIL " .. table.concat(bad, "; "))
