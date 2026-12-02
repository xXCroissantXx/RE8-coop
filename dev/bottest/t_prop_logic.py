"""t_prop_logic.py (dev test, two bots, the latest save's first village house): a prop one player opens is opened in
the other game too - its logic state, not only its animation. Playtest 2026-11-30: the owner opened a closet
(sm82_010_Closet_04_PLOpen); it showed open for the friend, who still had to open it again. Such props have two trees:
the motion tree (via.motion.MotionFsm2, the animation: shared) and the logic tree (via.behaviortree.BehaviorTree, the
one that offers "Open": InteractCheck -> Event -> End / InteractCheck_Opened), which wasn't.
A stands in front of PROP and presses the real interact (input 3060664338, snip/_press.lua); B stays where it is.
Every 0.3 s, in both: the prop's logic node, its motion node, the player's Jacked flag and place, the prop's
interactions (InteractNormal objects under it: drawn or not).
PASS: A's logic went from where it started (InteractCheck, or a rest state: a drawer open, InteractCheck_Opened) to
another rest state R (End, InteractCheck_<...>); B's logic reached R within 10 s of A's; B's player was never jacked
(an event state of the friend's would play the event on B's player); at the end B's interactions are drawn as A's
(the open prompt gone in both). Reported: how far the event carried A's player (a passage, > 1.5 m, is each player's
own and isn't shared).
A prop used for good (End), or not alike in both games, can't be tested: load the save again in both
(load_slot.py A 3 tps, load_slot.py B 3 tps; slot 3's house with a drawer and a stuck door: 124.8,-35.7,192.9).
Start "success": A doesn't press; the game's own success call for an interaction, OnSuccessInteract(A's player) on
the prop's drawn InteractNormal, is made instead, and the prop's logic plays its event on A's player from there. For
when no prompt shows (2026-12-02: after the bots' loads the interact manager never picked a nearest interaction - no
prompt, so no press - though the props were registered). Any other start: A's logic is set to that node.

    python -I t_prop_logic.py [prop name] [stand m] [start]   (default sm32_005_WashStand_00_Turn, the faucet; 0.9 m)
"""
import math, os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402
PROP = sys.argv[1] if len(sys.argv) > 1 else "sm32_005_WashStand_00_Turn"
STAND = float(sys.argv[2]) if len(sys.argv) > 2 else 0.9
START_NODE = sys.argv[3] if len(sys.argv) > 3 else None
INTERACT = 3060664338


def lua(c, code, t=15):
    ok, r = v8bots.lua(c, code, t)
    return (str(r) if ok else "ERR " + str(r)).strip()


LIB = r"""
TPLG = TPLG or {}
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
-- the nearest set model named name with a logic tree (exact type) and a motion tree
function TPLG.prop(name)
    local pp = B.player():call("get_Transform"):call("get_Position")
    local best, bd
    for _, bt in ipairs(B.find_all("via.behaviortree.BehaviorTree")) do
        local tn = safe(function() return bt:get_type_definition():get_full_name() end)
        local go = tn == "via.behaviortree.BehaviorTree" and safe(bt.call, bt, "get_GameObject")
        if go and safe(go.call, go, "get_Name") == name then
            local fsm = safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.motion.MotionFsm2"))
            local p = safe(function() return go:call("get_Transform"):call("get_Position") end)
            local d = p and (p.x - pp.x) ^ 2 + (p.y - pp.y) ^ 2 + (p.z - pp.z) ^ 2 or 1e9
            if fsm and (not bd or d < bd) then best, bd = { go = go, bt = bt, fsm = fsm }, d end
        end
    end
    return best
end
-- logic | motion | jacked | our place | the interactions under it (name:1 drawn / name:0)
function TPLG.row(name)
    local t = TPLG.prop(name)
    if not t then return "none" end
    local me = B.player()
    local p = me:call("get_Transform"):call("get_Position")
    local mo = me:call("getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
    local l0 = mo and mo:call("getLayer", 0)
    local ch = {}
    for _, c in ipairs(B.find_all("app.InteractNormal")) do
        local g = safe(c.call, c, "get_GameObject")
        local tr = g and safe(g.call, g, "get_Transform")
        for _ = 1, 4 do
            tr = tr and safe(tr.call, tr, "get_Parent")
            local pg = tr and safe(tr.call, tr, "get_GameObject")
            if pg and pg:get_address() == t.go:get_address() then
                ch[#ch + 1] = tostring(safe(g.call, g, "get_Name")) .. ":" .. (safe(g.call, g, "get_DrawSelf") == true and "1" or "0")
                break
            end
        end
    end
    table.sort(ch)
    return string.format("%s|%s|%s|%.2f %.2f %.2f|%s", tostring(safe(t.bt.call, t.bt, "getCurrentNodeName", 0)),
        tostring(safe(t.fsm.call, t.fsm, "getCurrentNodeName", 0)), tostring(l0 and safe(l0.call, l0, "get_Jacked") == true),
        p.x, p.y, p.z, table.concat(ch, ","))
end
-- in front of it (its +Z), d m off, facing it
function TPLG.stand(name, d)
    local t = TPLG.prop(name)
    if not t then return "none" end
    local tr = t.go:call("get_Transform")
    local q, ax = tr:call("get_Position"), tr:call("get_AxisZ")
    local me = B.player()
    local y = me:call("get_Transform"):call("get_Position").y
    local x, z = q.x + ax.x * d, q.z + ax.z * d
    local th = math.atan(-ax.x, -ax.z)
    local mc = me:call("getComponent(System.Type)", sdk.typeof("app.MoveController"))
    mc:call("warp(via.vec3, via.Quaternion)", Vector3f.new(x, y, z), Quaternion.new(math.cos(th / 2), 0.0, math.sin(th / 2), 0.0))
    return string.format("%.2f %.2f %.2f", x, y, z)
end
-- is the prop's prompt shown to our player
function TPLG.prompt(name)
    local t = TPLG.prop(name)
    if not t then return "none" end
    for _, c in ipairs(B.find_all("app.InteractNormal")) do
        local g = safe(c.call, c, "get_GameObject")
        local tr = g and safe(g.call, g, "get_Transform")
        for _ = 1, 4 do
            tr = tr and safe(tr.call, tr, "get_Parent")
            local pg = tr and safe(tr.call, tr, "get_GameObject")
            if pg and pg:get_address() == t.go:get_address() then
                if safe(c.call, c, "IsNowInteractTextOrButtonDisp") == true or safe(c.call, c, "IsNowInteractTextDisp") == true then return "shown" end
                break
            end
        end
    end
    return "not shown"
end
-- the interaction's success, as the game's interact confirms a press: OnSuccessInteract(our player) on the prop's
-- drawn InteractNormal (its logic takes it from there: its event plays on our player)
function TPLG.success(name)
    local t = TPLG.prop(name)
    if not t then return "none" end
    for _, c in ipairs(B.find_all("app.InteractNormal")) do
        local g = safe(c.call, c, "get_GameObject")
        local tr = g and safe(g.call, g, "get_Transform")
        for _ = 1, 4 do
            tr = tr and safe(tr.call, tr, "get_Parent")
            local pg = tr and safe(tr.call, tr, "get_GameObject")
            if pg and pg:get_address() == t.go:get_address() then
                if safe(g.call, g, "get_DrawSelf") == true then
                    local ok = pcall(c.call, c, "OnSuccessInteract(via.GameObject)", B.player())
                    return "OnSuccessInteract on " .. tostring(safe(g.call, g, "get_Name")) .. " ok=" .. tostring(ok)
                end
                break
            end
        end
    end
    return "no drawn interaction under it"
end
-- the prop's logic set to node (setup: a used prop put back; or its own event)
function TPLG.start(name, node)
    local t = TPLG.prop(name)
    if not t then return "none" end
    if safe(t.bt.call, t.bt, "hasNode(System.String)", node) ~= true then return "no node " .. node end
    local ok = pcall(t.bt.call, t.bt, "setCurrentNode(System.String, System.UInt32, via.behaviortree.SetNodeInfo)", node, 0, nil)
    return "set " .. node .. " ok=" .. tostring(ok)
end
return "lib ready"
"""


def parse(row):
    p = row.split("|")
    if len(p) != 5:
        return None
    x, y, z = (float(v) for v in p[3].split())
    return {"logic": p[0], "motion": p[1], "jacked": p[2] == "true", "pos": (x, y, z), "inter": p[4]}


def at_rest(st):
    return st == "End" or (st.startswith("InteractCheck_") and len(st) > len("InteractCheck_"))


def main():
    for c in "AB":
        print(c, lua(c, LIB, 30), "|", lua(c, "B.god_on() if BOT_WALK then BOT_WALK.on = false BOT_WALK.follow2 = false end "
                                         "if BOT_FIGHT then BOT_FIGHT.on = false end return B.state()"))
    if lua("A", "return tostring(PRESS ~= nil)") != "true":
        print("A", lua("A", open(os.path.join(HERE, "snip", "_press.lua"), encoding="utf-8").read(), 20))
    a0, b0 = parse(lua("A", "return TPLG.row('%s')" % PROP)), parse(lua("B", "return TPLG.row('%s')" % PROP))
    if not a0 or not b0:
        print("SKIP no %s with both trees in both games (A: %s, B: %s)" % (PROP, a0, b0))
        return 2
    print("before: A", a0, "\n        B", b0)
    start = a0["logic"]
    if start != b0["logic"] or start == "End" or not (start == "InteractCheck" or at_rest(start)):
        print("SKIP %s is used already or not alike (A %s, B %s): load the save again in both" % (PROP, a0["logic"], b0["logic"]))
        return 2
    print("A stands at", lua("A", "return TPLG.stand('%s', %f)" % (PROP, STAND)))
    time.sleep(1.5)
    print("A's prompt:", lua("A", "return TPLG.prompt('%s')" % PROP))
    if START_NODE == "success":
        print("A starts it:", lua("A", "return TPLG.success('%s')" % PROP))
    elif START_NODE:
        print("A starts it:", lua("A", "return TPLG.start('%s', '%s')" % (PROP, START_NODE)))
    else:
        print("press:", lua("A", "PRESS[%d] = os.clock() + 0.15 return 'pressed'" % INTERACT))
    rows, t0 = [], time.time()
    a_rest_t, b_match_t, a_left = None, None, False
    last = None
    while time.time() - t0 < 25:
        a, b = parse(lua("A", "return TPLG.row('%s')" % PROP, 5)), parse(lua("B", "return TPLG.row('%s')" % PROP, 5))
        t = time.time() - t0
        if a and b:
            rows.append((t, a, b))
            key = (a["logic"], a["motion"], a["jacked"], a["inter"], b["logic"], b["motion"], b["jacked"], b["inter"])
            if key != last:
                print("%5.1f A %-22s %-40s jk=%-5s %s | B %-22s %-40s jk=%-5s %s" % (t, a["logic"], a["motion"], a["jacked"], a["inter"],
                                                                                  b["logic"], b["motion"], b["jacked"], b["inter"]))
                last = key
            if a["logic"] != start:
                a_left = True
            if a_left and a_rest_t is None and at_rest(a["logic"]) and a["logic"] != start and not a["jacked"]:
                a_rest_t = t
            if a_rest_t is not None and b_match_t is None and b["logic"] == a["logic"]:
                b_match_t = t
            if a_rest_t is not None and (b_match_t is not None or t - a_rest_t > 10):
                time.sleep(1.0)
                break
        time.sleep(0.3)
    a1, b1 = rows[-1][1], rows[-1][2]
    jacked_a = [r[1]["pos"] for r in rows if r[1]["jacked"]]
    carried = max((math.dist(jacked_a[0], p) for p in jacked_a), default=0.0)
    carried_end = math.dist(jacked_a[0], a1["pos"]) if jacked_a else 0.0
    print("A's player in the event: %d looks jacked, carried up to %.2f m, %.2f m from where it began at the end" % (len(jacked_a), carried, carried_end))
    fails = []
    if not a_left:
        print("SKIP A's press didn't start the prop (A's logic stayed %s): A not in front of it? (prompt: %s)" % (start, lua("A", "return TPLG.prompt('%s')" % PROP)))
        return 2
    if a_rest_t is None:
        fails.append("A's logic never came to rest (%s)" % a1["logic"])
    if b_match_t is None:
        fails.append("B's logic didn't follow A's: B %s, A %s" % (b1["logic"], a1["logic"]))
    if any(r[2]["jacked"] for r in rows):
        fails.append("B's player was jacked")
    if b1["inter"] != a1["inter"]:
        fails.append("B's interactions %s, A's %s" % (b1["inter"], a1["inter"]))
    if fails:
        print("FAIL " + "; ".join(fails))
        return 1
    print("PASS %s: A %s -> B %s %.1f s after A's came to rest; B never jacked; interactions alike (%s)" % (
        PROP, a1["logic"], b1["logic"], b_match_t - a_rest_t, b1["inter"]))
    return 0


if __name__ == "__main__":
    sys.exit(main())
