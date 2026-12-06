"""t_coat_pause.py (dev test, B in third person, in play): a coat on a chain holds still while the game is paused
(owner 2026-12-05: "whenever you're paused as chris his jacket starts flaring up"; and the body's coat bones now take
the chain's turns every frame, coop8_ghost coat.apply, paused too). B wears LOOK (default chris_coat) on its own body,
stands still, and opens the game's pause menu with Esc for 4 s (real keys, to B's window only, after the owner has been
idle: botkeys, which waits for that). B records its body's coat (each strand's last joint, in the frame of Spine_2,
which it hangs from) and whether the pause menu is drawn, from before the keys wait until after they're sent (the last
30 s kept).
PASS:
  - the pause menu was drawn for 3 s or more
  - from 0.5 s after it opened, no strand more than 0.03 m from where it was then (nothing creeps while paused)
  - none more than 0.06 m from where it hung before the pause (nothing flared up)
    python -I t_coat_pause.py [look]"""
import os, sys, time, math, statistics
sys.stdout.reconfigure(encoding="utf-8")
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402
import botkeys  # noqa: E402

LOOK = sys.argv[1] if len(sys.argv) > 1 else "chris_coat"


def L(code, t=15):
    ok, r = v8bots.lua("B", code, t)
    lines = [x for x in str(r).splitlines() if not x.startswith("[B]")]
    return "\n".join(lines).strip()


def built_as(want, timeout=20):
    t0 = time.time()
    while time.time() - t0 < timeout:
        r = L("local s = coop8_ghost_self_state() return tostring(s.key) .. ' ' .. tostring(s.shown) .. ' ' .. tostring(s.objs)")
        k, shown, n = (r.split() + ["", "", ""])[:3]
        if k == want and shown == "true" and n not in ("", "0"):
            return True
        time.sleep(0.5)
    return False


REC = r"""
TCP_GEN = (TCP_GEN or 0) + 1
local my = TCP_GEN
local R = { t0 = os.clock(), rows = {} }
TCP = R
local name = "coop8_self_" .. coop8_look_by_key(TCP_LOOK).parts[1]:match("[^/]+$")
local sm = sdk.get_native_singleton("via.SceneManager")
local scene = sdk.call_native_func(sm, sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local rtr = scene:call("findGameObject(System.String)", name):call("get_Transform")
local j0 = rtr:call("getJointByName", "Spine_2")
local ends = {}
for s = 0, 9 do for k = 5, 1, -1 do ends[s] = ends[s] or rtr:call("getJointByName", "coat_" .. s .. "_" .. k) end end
local mgo, look_t = nil, -1
re.on_frame(function()
    if TCP_GEN ~= my or R.done then return end
    local now = os.clock() - R.t0
    if now > 600 then R.done = true return end
    if #R.rows > 3000 then R.rows = { table.unpack(R.rows, #R.rows - 1500) } end
    pcall(function()
        if not mgo and now - look_t > 0.25 then
            look_t = now
            local m = B.find_all("app.GUIPauseMenu")[1]
            mgo = m and m:call("get_GameObject")
        end
        local drawn = mgo ~= nil and mgo:call("get_DrawSelf") == true
        local p0, q = j0:call("get_Position"), j0:call("get_Rotation")
        local qi = q:conjugate()
        local row = { string.format("%.3f %d", now, drawn and 1 or 0) }
        for s = 0, 9 do
            local p = ends[s]:call("get_Position")
            local v = qi * Vector3f.new(p.x - p0.x, p.y - p0.y, p.z - p0.z)
            row[#row + 1] = string.format("%.3f,%.3f,%.3f", v.x, v.y, v.z)
        end
        R.rows[#R.rows + 1] = table.concat(row, " ")
    end)
end)
return "recording"
"""

before = L("return tostring(coop8_my_look)")
result = None
try:
    if L("local s = B.state() return tostring(s:find('tps=true') ~= nil)") != "true":
        result = "SKIP: B isn't in third person"
    else:
        L('if bot and bot.unpause then bot.unpause.on = false end return 1')
        L("coop8_set_look('%s') return 1" % LOOK)
        if not built_as(LOOK):
            result = "FAIL: B's own body wasn't built as %s in 20 s" % LOOK
    if result is None:
        time.sleep(2.0)
        L('TCP_LOOK = "%s"' % LOOK + REC)
        time.sleep(1.5)
        sent = botkeys.send("B", "seq", ["esc", "wait:4.0", "esc", "wait:0.5"])
        time.sleep(1.0)
        L("TCP.done = true return 1")
        rows = [r for r in L("return table.concat(TCP.rows, string.char(10))", 30).splitlines() if r[:1].isdigit()]
        data = [(float(r.split()[0]), r.split()[1] == "1", [tuple(float(v) for v in e.split(",")) for e in r.split()[2:12]])
                for r in rows]
        paused = [d for d in data if d[1]]
        if not sent:
            result = "SKIP: the keys weren't sent to B's window"
        elif len(data) < 30:
            result = "FAIL only %d frames recorded" % len(data)
        elif not paused or paused[-1][0] - paused[0][0] < 3.0:
            result = "FAIL the pause menu wasn't drawn for 3 s (%s)" % (
                "%.1f s" % (paused[-1][0] - paused[0][0]) if paused else "never")
        else:
            t_open = paused[0][0]
            pre = [d for d in data if t_open - 1.5 < d[0] < t_open - 0.1]
            rest = [tuple(statistics.mean(d[2][s][k] for d in pre) for k in range(3)) for s in range(10)]
            settled = [d for d in paused if d[0] >= t_open + 0.5]
            ref = settled[0][2]
            creep = [max(math.dist(d[2][s], ref[s]) for d in settled) for s in range(10)]
            off = [max(math.dist(d[2][s], rest[s]) for d in settled) for s in range(10)]
            line = "while paused (%.1f s, %d frames): moved (m) %s; from where it hung before: largest %.3f m" % (
                paused[-1][0] - t_open, len(settled), " ".join("%d:%.3f" % (s, creep[s]) for s in range(10)), max(off))
            if max(creep) > 0.03:
                result = "FAIL the coat moved while paused; " + line
            elif max(off) > 0.06:
                result = "FAIL the coat stood out from where it hung; " + line
            else:
                result = "PASS %s's coat holds still while paused: %s" % (LOOK, line)
finally:
    import close_pause
    close_pause.main("B")
    L('if bot and bot.unpause then bot.unpause.on = true end return 1')
    L("coop8_set_look('%s') return 1" % (before if before and before != "nil" else "ethan"))
print("t_coat_pause (%s): %s" % (LOOK, result))
