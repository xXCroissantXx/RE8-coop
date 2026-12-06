"""t_coat_follow.py (dev test, two bots: A draws B's body; B in third person with 1 m clear around it): a coat on a chain
moves on the friend's body. The coats are GPU cloth in the game, which a script can't set up: a chain from the game's
model gallery (Moreau's coat, COOP8_LOOKS part_chain) moves the coat part's bones instead. But the body's own mesh has
the same coat bones, unmoved, and the coat part follows the body's bones (SameJointsConstraint): the chain's work was
thrown away and the coat hung like a stiff tube (owner 2026-12-05, the friend's video: "cloth physics for hiesenberg
isn't working properly"; bots: the coat part's bones never 1 mm from the body's on a fast turn, their shape in the
body's frame the same to 1 cm). Its front-left strands (coat_0, coat_1) have no nodes in that chain at all.
B picks Ethan, then LOOK (default heisenberg; chris_coat too): A builds the body again as it. A records the drawn coat
(the body's coat_s_5, or coat_s_4 where a strand ends there, in the frame of the bone it hangs from, Spine_2) while B turns 120 degrees on the spot.
With "self", the same on B's own body in third person (the coat part follows our body's first part the same way): B
records it.
PASS:
  - the strands the chain moves (2-9): 6 or more swing 0.10 m or more from where they hung before the turn
  - the front-left ones (0, 1): both swing 0.10 m or more (they follow the front-right ones, mirrored)
  - all back within 0.06 m of where they hung, 2.5 s after the turn
  - none more than 1.0 m from it at any time (nothing thrown: the turn is an instant warp, harder than any player's,
    and Heisenberg's long front strands swing up to ~0.7 m on it; a strand that ran away read 10^38 m)
    python -I t_coat_follow.py [look] [self]"""
import os, sys, time, math, statistics
sys.stdout.reconfigure(encoding="utf-8")
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import v8bots

LOOK = sys.argv[1] if len(sys.argv) > 1 else "heisenberg"
SELF = len(sys.argv) > 2 and sys.argv[2] == "self"
REC_BOT = "B" if SELF else "A"
WHO = "B's own body" if SELF else "the friend's body"


def L(c, code, t=15):
    ok, r = v8bots.lua(c, code, t)
    lines = [x for x in str(r).splitlines() if not x.startswith("[%s]" % c)]
    return "\n".join(lines).strip()


def built_as(want, timeout=20):
    t0 = time.time()
    while time.time() - t0 < timeout:
        if SELF:
            # Ethan is the game's own model: no parts of ours
            r = L("B", "local s = coop8_ghost_self_state() return tostring(s.key) .. ' ' .. tostring(s.shown) .. ' ' .. tostring(s.objs)")
            k, shown, n = (r.split() + ["", "", ""])[:3]
            if (want == "ethan" and n == "0") or (k == want and shown == "true" and n not in ("", "0")):
                return True
        else:
            r = L("A", "local s = coop8_ghost_body_state() return tostring(coop8_ghost_look_state().built_as) .. ' ' .. tostring(s.state)")
            if r == want + " ready":
                return True
        time.sleep(0.5)
    return False


REC = r"""
TCF_GEN = (TCF_GEN or 0) + 1
local my = TCF_GEN
local R = { t0 = os.clock(), rows = {} }
TCF = R
local rtr
if TCF_SELF then
    -- our own body's first part (coop8_self_<file>)
    local name = "coop8_self_" .. coop8_look_by_key(TCF_SELF).parts[1]:match("[^/]+$")
    local sm = sdk.get_native_singleton("via.SceneManager")
    local scene = sdk.call_native_func(sm, sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    rtr = scene:call("findGameObject(System.String)", name):call("get_Transform")
else
    rtr = coop8_ghost_body():call("get_Transform")
end
-- the coat's places in the frame of the bone it hangs from (Spine_2): a stiff coat never moves there, whatever the
-- body does. (The transform and its root joint turn a frame before the other joints do: B's own body on a snap turn,
-- one frame with every strand 0.5-0.75 m off in the root's frame and the next back within 1 cm, a swing never drawn.)
-- The turn itself is read from the transform.
local j0 = rtr:call("getJointByName", "Spine_2")
-- Even so, on B's own body the coat's joints lag Spine_2 by a frame on a snap turn (all of them, the strands' tops
-- too, which hang fixed from it): such a frame is marked stale ("1") and left out
local tops, top0 = {}, nil
for s = 0, 9 do tops[s] = rtr:call("getJointByName", "coat_" .. s .. "_0") end
local ends = {}
for s = 0, 9 do
    -- the strand's last joint: coat_s_5 (Heisenberg), coat_s_4 (Chris)
    for k = 5, 1, -1 do ends[s] = ends[s] or rtr:call("getJointByName", "coat_" .. s .. "_" .. k) end
end
re.on_frame(function()
    if TCF_GEN ~= my or R.done then return end
    local now = os.clock() - R.t0
    if now > 4.5 then R.done = true return end
    pcall(function()
        local p0, q = j0:call("get_Position"), j0:call("get_Rotation")
        local qi = q:conjugate()
        local f = rtr:call("get_Rotation") * Vector3f.new(0, 0, 1)
        local stale, t = false, {}
        for s = 0, 9 do
            local p = tops[s]:call("get_Position")
            t[s] = qi * Vector3f.new(p.x - p0.x, p.y - p0.y, p.z - p0.z)
        end
        top0 = top0 or t
        for s = 0, 9 do
            local a, b = t[s], top0[s]
            if math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2) > 0.03 then stale = true end
        end
        local row = { string.format("%.3f %.2f %d", now, math.deg(math.atan(f.x, f.z)), stale and 1 or 0) }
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
TURN = """local go = B.player() local tr = go:call("get_Transform") local q = tr:call("get_Rotation") local p = tr:call("get_Position")
local f = q * Vector3f.new(0, 0, 1) local th = math.atan(f.x, f.z) + math.rad(%f)
local mc = go:call("getComponent(System.Type)", sdk.typeof("app.MoveController"))
mc:call("warp(via.vec3, via.Quaternion)", p, Quaternion.new(math.cos(th / 2), 0, math.sin(th / 2), 0)) return 1"""

before = L("B", "return tostring(coop8_my_look)")
result = None
try:
    if L("B", "local s = B.state() return tostring(s:find('tps=true') ~= nil)") != "true":
        result = "SKIP: B isn't in third person"
    else:
        L("B", "coop8_set_look('ethan') return 1")
        if not built_as("ethan"):
            result = "FAIL: %s wasn't built as Ethan in 20 s" % WHO
        else:
            L("B", "coop8_set_look('%s') return 1" % LOOK)
            if not built_as(LOOK):
                result = "FAIL: %s wasn't built as %s in 20 s" % (WHO, LOOK)
    if result is None:
        time.sleep(1.5)
        L(REC_BOT, "TCF_SELF = %s" % ('"%s"' % LOOK if SELF else "nil") + REC)
        time.sleep(1.2)
        L("B", TURN % 120.0)
        time.sleep(3.6)
        rows = [r for r in L(REC_BOT, "return table.concat(TCF.rows, string.char(10))", 30).splitlines() if r[:1].isdigit()]
        every = [(float(r.split()[0]), float(r.split()[1]), [tuple(float(v) for v in e.split(",")) for e in r.split()[3:13]],
                  r.split()[2] == "1") for r in rows]
        data = [d[:3] for d in every if not d[3]]
        stale = len(every) - len(data)
        if len(data) < 30:
            raise SystemExit("t_coat_follow (%s): FAIL only %d frames recorded" % (LOOK, len(data)))
        y0 = data[0][1]
        turn_t = next((d[0] for d in data if abs(((d[1] - y0 + 180) % 360) - 180) > 2), None)
        if turn_t is None:
            result = "FAIL: %s never turned (%d frames)" % (WHO, len(data))
        else:
            pre = [d for d in data if d[0] < turn_t - 0.05]
            post = [d for d in data if d[0] >= turn_t]
            late = [d for d in data if d[0] >= turn_t + 2.5]
            swing, back, far = [], [], []
            for s in range(10):
                rest = tuple(statistics.mean(d[2][s][k] for d in pre) for k in range(3))
                swing.append(max(math.dist(d[2][s], rest) for d in post))
                back.append(max(math.dist(d[2][s], rest) for d in late) if late else 9.9)
            moved = [s for s in range(2, 10) if swing[s] >= 0.10]
            line = "strands swung (m) " + " ".join("%d:%.2f" % (s, swing[s]) for s in range(10)) + \
                "; 2.5 s after: largest %.2f m (%d frames, %d after, %d stale left out)" % (max(back), len(data), len(late), stale)
            if len(moved) < 6:
                result = "FAIL the coat as stiff as the body: %d of the chain's strands swung 0.10 m+ on a 120 degree turn; %s" % (len(moved), line)
            elif min(swing[0], swing[1]) < 0.10:
                result = "FAIL the front-left strands stiff (0: %.2f m, 1: %.2f m); %s" % (swing[0], swing[1], line)
            elif max(back) > 0.06:
                result = "FAIL the coat not back where it hung 2.5 s after the turn; %s" % line
            elif max(swing) > 1.0:
                result = "FAIL a strand flung %.2f m; %s" % (max(swing), line)
            else:
                result = "PASS %s's coat moves on %s: %s" % (LOOK, WHO, line)
finally:
    L("B", TURN % -120.0)
    L("B", "coop8_set_look('%s') return 1" % (before if before and before != "nil" else "ethan"))
print("t_coat_follow (%s%s): %s" % (LOOK, ", self" if SELF else "", result))
