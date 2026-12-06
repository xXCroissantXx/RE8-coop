"""t_same_move_live.py (dev test, two bots, ~25 s): two players in one scripted move. Playtest 2026-12-05: the friend,
in first person, crawled through the cellar's closet passage 4.4 s behind the owner and saw him crouched in the air
above him (ahead in the same crawl, then at its way out); crawling under the cabinet together the owner saw the two
bodies overlap. While our player's move runs, the friend's body is hidden if the friend has been in that same move
(coop8_ghost.lua same_move, rules: snip/t_same_move.lua).
Here both bots use the village's elevator lever (sm80_078_ElevatorLever_01_On: its own animation tree runs it, under
its PlayerControl, like the cellar's passage; a 3.3 s move), each its own copy (the lever's state is kept out of the
link for the test): B pulls it, A pulls it 1 s later. A records every frame whether its own player is in a move and
whether B's body is drawn (coop8_ghost_body's shown flag). Both pull the same lever, so both bodies stand at its spot
and the too-close rule (t_ghost_close) would hide B's body on its own: it is off in A for the run (coop8_test_close_near
= 0), so only the same-move rule is measured.
PASS: B's body drawn in A before A's move (90% of frames), hidden in A's move (95% of its frames after the first two),
drawn again within 1 s after it.
    python -I t_same_move_live.py            (both bots in the same save, the lever loaded: load_slot.py A 3 / B 3)
    TSM_SABOTAGE=1 (env)                     A's rule switched off for the run: must FAIL
"""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402
sys.stdout.reconfigure(encoding="utf-8")

LEVER = "sm80_078_ElevatorLever_01_On"


def lua(c, code, t=15):
    ok, r = v8bots.lua(c, code, t)
    return r if ok else "ERROR " + str(r)


# the lever on this bot: its motion tree back to the start, its state kept out of the link (muted) or back in it
LEVER_SET = """local mute = %s
local scene = sdk.call_native_func(sdk.get_native_singleton('via.SceneManager'), sdk.find_type_definition('via.SceneManager'), 'get_CurrentScene')
for _, c in ipairs(scene:call('findComponents(System.Type)', sdk.typeof('via.motion.MotionFsm2')):get_elements()) do
  local g = c:call('get_GameObject')
  if g:call('get_Name') == '%s' then
    local p = g:call('get_Transform'):call('get_Position')
    local id = string.format('%%s@%%.1f,%%.1f,%%.1f', g:call('get_Name'), p.x, p.y, p.z)
    if coop8_gimmicks then coop8_gimmicks.muted[id] = mute or nil end
    local ok = pcall(c.call, c, 'setCurrentNode(System.String, System.UInt32, via.behaviortree.SetNodeInfo)', 'sm80_000_Event_Lever_Down_PS', 0, nil)
    return id .. ' reset=' .. tostring(ok)
  end
end
return 'none'"""
PRESS = """for _, c in ipairs(B.find_all('app.InteractEventAction')) do
  local ok, n = pcall(function() return c:call('get_GameObject'):call('get_Name') end)
  if ok and n == '%s' then return 'press ' .. tostring(pcall(c.call, c, 'startInteract()')) end
end
return 'no lever'""" % LEVER
REC = """TSM = { rows = {}, done = false, t0 = os.clock() }
local X = TSM
re.on_frame(function()
  if X.done or #X.rows > 4000 then return end
  local pl = B.player()
  if not pl then return end
  local l0 = pl:call('getComponent(System.Type)', sdk.typeof('via.motion.Motion')):call('getLayer', 0)
  local jk = l0:call('get_Jacked') == true
  local key = jk and jack_key_for and jack_key_for(pl) or '-'
  local _, shown = coop8_ghost_body()
  X.rows[#X.rows + 1] = string.format('%.3f %s %s %s', os.clock() - X.t0, jk and 'J' or '-', shown and '1' or '0', tostring(key))
end)
return 'recording'"""
SHOWN = "local g, s = coop8_ghost_body() return tostring(g ~= nil) .. ' ' .. tostring(s)"


def main():
    sabotage = os.environ.get("TSM_SABOTAGE") == "1"
    print("A lever:", lua("A", LEVER_SET % ("true", LEVER)))
    print("B lever:", lua("B", LEVER_SET % ("true", LEVER)))
    print("B:", lua("B", "return tostring(B.warp(3.5, -28.1, 14.1)):sub(1, 40)"))
    print("A:", lua("A", "return tostring(B.warp(2.0, -28.1, 15.8)):sub(1, 40)"))
    print("A's too-close rule off:", lua("A", "coop8_test_close_near = 0 return 'ok'"))
    if sabotage:
        print("sabotage:", lua("A", "TSM_REAL = TSM_REAL or coop8_ghost_same_move coop8_ghost_same_move = function() return false end return 'rule off'"))
    try:
        shown = ""
        for _ in range(20):
            time.sleep(1.0)
            shown = lua("A", SHOWN)
            if shown == "true true": break
        if shown != "true true":
            print("SKIP t_same_move_live: B's body isn't drawn in A (%s)" % shown)
            return 2
        print(lua("A", REC))
        time.sleep(1.0)
        print("B", lua("B", PRESS))
        time.sleep(1.0)
        print("A", lua("A", PRESS))
        time.sleep(6.0)
        out = lua("A", "TSM.done = true return table.concat(TSM.rows, string.char(10))", 20)
    finally:
        if sabotage: print("rule back:", lua("A", "coop8_ghost_same_move = TSM_REAL or coop8_ghost_same_move return 'ok'"))
        print("A's too-close rule back:", lua("A", "coop8_test_close_near = nil return 'ok'"))
        print("A lever back:", lua("A", LEVER_SET % ("false", LEVER)))
        print("B lever back:", lua("B", LEVER_SET % ("false", LEVER)))
    rows = [r.split() for r in out.splitlines() if len(r.split()) == 4]
    if os.environ.get("TSM_DUMP") == "1":          # the frames where A's move or B's body's drawn flag changes
        prev = None
        for r in rows:
            if prev is None or r[1:3] != prev[1:3]: print("  ", " ".join(r))
            prev = r
    first = next((i for i, r in enumerate(rows) if r[1] == "J"), None)
    if first is None:
        print("FAIL t_same_move_live: A's own move never started (%d frames)" % len(rows))
        return 1
    last = max(i for i, r in enumerate(rows) if r[1] == "J")
    before = rows[:first]
    during = rows[first + 2:last + 1]
    after = [r for r in rows[last + 1:] if float(r[0]) <= float(rows[last][0]) + 1.0]
    key = rows[first][3]
    b_shown = sum(r[2] == "1" for r in before) / max(1, len(before))
    d_hidden = sum(r[2] == "0" for r in during) / max(1, len(during))
    a_back = next((float(r[0]) - float(rows[last][0]) for r in after if r[2] == "1"), None)
    msg = ("A's move %s %.2f-%.2f s; B's body drawn before it %.0f%% of %d frames, hidden in it %.0f%% of %d, drawn again "
           "%s after it" % (key, float(rows[first][0]), float(rows[last][0]), 100 * b_shown, len(before), 100 * d_hidden,
                            len(during), "never (1 s)" if a_back is None else "%.2f s" % a_back))
    ok = b_shown >= 0.9 and len(during) > 10 and d_hidden >= 0.95 and a_back is not None
    print(("PASS" if ok else "FAIL") + " t_same_move_live: " + msg)
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
