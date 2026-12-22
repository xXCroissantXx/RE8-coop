"""t_fp_pose_standin.py (dev only, review 2026-12-21): a first-person friend in a scripted move whose clip list never
comes in here: their own pose stands in on their body for the whole move, and lets go when the move ends. (Before: the
body stood idle, gliding.) Both bots in the game and linked, B (the actor) in first person; run t_jack_smooth's prop.
The viewer's coop8_ghost_jack is wrapped to lose the list's path for the run.

    python -I t_fp_pose_standin.py
"""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import v8bots  # noqa: E402
import t_jack_smooth as J  # noqa: E402


def lua(c, code, t=15):
    ok, r = v8bots.lua(c, code, t)
    return (str(r) if ok else "ERR " + str(r)).strip()


prop = os.environ.get("PROP", "sm83_219_Shelf_00_MoveBreak")
if lua("B", "local m = sdk.find_type_definition('app.UtilApp'):get_method('isTPSGameMode') return tostring(m:call(nil))") != "false":
    print("SKIP B isn't in first person"); sys.exit(3)
where = lua("B", J.FIND_PROP % prop)
if len(where.split()) != 3:
    print("SKIP no prop near B: " + where); sys.exit(3)
x, y, z = [float(v) for v in where.split()]
lua("B", "return B.warp(%f, %f, %f)" % (x + 1.3, y, z)); lua("A", "return B.warp(%f, %f, %f)" % (x + 4.3, y, z + 2.0))
time.sleep(2)
lua("A", "OLD_JACK = coop8_ghost_jack coop8_ghost_jack = function(k, p, c, m) return OLD_JACK(k, nil, c, m) end PS = {} "
         "re.on_pre_application_entry('EndRendering', function() if PS and #PS < 3000 then PS[#PS+1] = coop8_ghost_pose_active() and 1 or 0 end end) return 1")
try:
    lua("B", "return tostring(pcall(TJS_PROP.call, TJS_PROP, 'startInteract()'))")
    t0, jacked = time.time(), []
    while time.time() - t0 < 12:
        j = lua("B", J.JACKED, 5) == "true"
        on = lua("A", "return tostring(coop8_ghost_pose_active())", 5) == "true"
        jacked.append((j, on))
        if any(a for a, _ in jacked) and not j and time.time() - t0 > 3:
            break
        time.sleep(0.1)
    time.sleep(1.0)
    after = lua("A", "return tostring(coop8_ghost_pose_active())")
    frames = lua("A", "local n = 0 for _, v in ipairs(PS) do n = n + v end return n .. ' of ' .. #PS")
finally:
    lua("A", "coop8_ghost_jack = OLD_JACK PS = nil return 1")
inside = [on for j, on in jacked if j]
ok = len(inside) >= 5 and sum(inside) >= 0.7 * len(inside) and after == "false"
print("%s the pose stood in on %d of %d looks during the move (%s frames), off after it: %s" % (
    "PASS" if ok else "FAIL", sum(inside), len(inside), frames, after == "false"))
sys.exit(0 if ok else 1)
