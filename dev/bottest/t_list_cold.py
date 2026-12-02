"""t_list_cold.py (dev only): a friend's event clip from a list this game has never loaded, on the friend's body.

In the viewer bot (default A; both bots in the game, linked, the friend idle): picks an event (MotionJackFsm2) in the
scene whose clip list this game hasn't loaded (its path not yet resolved to "_GE/...", and not asked for by this test
before; an object's - Environment/Props - before a cutscene's), and asks for it the way the friend's
"wjack <key> 0 <clip> <path>" does: coop8_ghost_jack(key, path, clip) - with the path the friend's game would send, its
resolved one: "_GE/" + the scene's spelling for the props seen so far (the shelf), else the scene's own (tried for 3 s
each). Every 0.1 s: which of clips 0-255 our DynamicMotionBank has, and the body's layer 0.

PASS:
  - the list is in within 6 s, by one of the two spellings (some clip id answers hasDynamicMotion);
  - meanwhile the body never shows the event's bank with no frames (EndFrame 0: what it held, under the friend's
    streamed pose, while a list wasn't in - every event since v0.2 until 2026-12-01);
  - asked for a clip the list has, the body plays it: bank 902, EndFrame > 0, the frame moving.

    python -I t_list_cold.py [A|B]
"""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402

C = sys.argv[1] if len(sys.argv) > 1 else "A"


def lua(code, t=15):
    ok, r = v8bots.lua(C, code, t)
    return (str(r) if ok else "ERR " + str(r)).strip()


PICK = r"""
TLC_USED = TLC_USED or {}
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local arr = scene:call("findComponents(System.Type)", sdk.typeof("via.motion.MotionJackFsm2"))
local props, other = nil, nil
for _, j in ipairs(arr and arr:get_elements() or {}) do
  pcall(function()
    for i = 0, (j:call("getActiveMotionBankCount") or 0) - 1 do
      local b = j:call("getActiveMotionBank", i)
      local ml = b and b:call("get_MotionList")
      local p = ml and ml:call("get_ResourcePath")
      if p and p:sub(1, 4) ~= "_GE/" and p:find("%.motlist$") and not TLC_USED[p] then
        if p:find("^Environment/Props/") then props = props or p else other = other or p end
      end
    end
  end)
end
local path = props or other
if not path then return "none" end
TLC_USED[path] = true
return path
"""
STATE = r"""
local g = coop8_ghost_body() if not g then return 'none' end
local mo = g:call('getComponent(System.Type)', sdk.typeof('via.motion.Motion'))
local db = mo:call('getDynamicMotionBank', 0)
local l = mo:call('getLayer', 0)
local has = {}
for k = 0, 255 do if db:call('hasDynamicMotion', 902, k, 0) == true then has[#has + 1] = k end end
return string.format('%.3f|%s|%s|%.2f|%.2f|%s', os.clock(), tostring(l:call('get_MotionBankID')), tostring(l:call('get_MotionID')),
  l:call('get_EndFrame') or -1, l:call('get_Frame') or -1, table.concat(has, ','))
"""


def main():
    shown = lua("local g, s = coop8_ghost_body() return tostring(g ~= nil and s)")
    if shown != "true":
        print("SKIP %s doesn't draw the friend's body (%s)" % (C, shown))
        return 3
    path = lua(PICK, 30)
    if path in ("none", "") or path.startswith("ERR"):
        print("SKIP no event list here that this game hasn't loaded (%s)" % path)
        return 3
    print("cold list:", path)
    t0 = time.time()
    rows, first, bad, want, asked = [], None, [], None, []
    while time.time() - t0 < 6.0:
        spell = "_GE/" + path if time.time() - t0 < 3.0 else path
        if spell != want:
            want = spell
            asked.append(want)
            print("   t%.2f asked for as %s: %s" % (time.time() - t0, want,
                  lua('return tostring(coop8_ghost_jack("t_list_cold", "%s", 0))' % want)))
        r = lua(STATE).split("|")
        if len(r) == 6:
            t, bank, clip, end, frame, has = float(r[0]), r[1], r[2], float(r[3]), float(r[4]), r[5]
            rows.append((time.time() - t0, bank, clip, end, frame, has))
            if has and first is None: first = (time.time() - t0, [int(x) for x in has.split(",")])
            if bank == "902" and end <= 0: bad.append((time.time() - t0, clip))
            if first is not None and time.time() - t0 > first[0] + 0.3: break
        time.sleep(0.1)
    for x in rows[:3] + rows[-2:]: print("   t%.2f layer0 %s:%s end %.1f frame %.1f | clips in: %s" % (x[0], x[1], x[2], x[3], x[4], x[5][:60]))
    res = []
    res.append(("the list is in within 6 s (%s)" % ("%.2f s as %s, clips %s" % (first[0], want, first[1][:8]) if first else "never"),
                first is not None))
    res.append(("the body never showed the event's bank with no frames while it loaded (%d frames)" % len(bad), not bad))
    played = False
    if first:
        k = first[1][0]
        lua('return tostring(coop8_ghost_jack("t_list_cold", "%s", %d))' % (want, k))
        samples = []
        for _ in range(5):
            time.sleep(0.15)
            r = lua(STATE).split("|")
            if len(r) == 6: samples.append((r[1], r[2], float(r[3]), float(r[4])))
        print("   clip %d: %s" % (k, ", ".join("%s:%s end %.1f frame %.1f" % s for s in samples)))
        on = [s for s in samples if s[0] == "902" and s[1] == str(k)]
        played = len(on) >= 2 and all(s[2] > 0 for s in on) and any(b[3] != a[3] for a, b in zip(on, on[1:]))
    res.append(("asked for a clip the list has, the body plays it (bank 902, EndFrame > 0, frame moving)", played))
    print("end:", lua("return tostring(coop8_ghost_jack(nil))"))
    for name, ok in res: print(("PASS " if ok else "FAIL ") + name)
    print("TLC %d/%d" % (sum(1 for _, ok in res if ok), len(res)))
    return 0 if all(ok for _, ok in res) else 1


if __name__ == "__main__":
    sys.exit(main())
