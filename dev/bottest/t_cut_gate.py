"""t_cut_gate.py (dev test, both bots, ~6 min; owner 2026-12-21: "for the gate you use bolt cutters on my friend didn't
see the bolt cutters when I opened the gate and then after it still showed the chain on the gate when I cut it but he
could still open it"). Both bots start Chapter2_1 and stand at the cutter gate
(sm81_154_FenceGate_00_DoubleDoor_CutOpen); the cutter (A unless B is named) uses its slot the way the game does once
the cutters are picked in the inventory (the slot's tree to Success: the cut, with the player in it).

1. before: both gates untouched (slot InteractCheck, chain drawn, both doors locked);
2. while the cut plays: the other game's chain plays the cut clip (a real clip: end frame > 0, the frame moving), and
   that game's own player is never taken by an event or moved; its slot is never set to Success;
3. after: both slots at End, neither chain drawn, both doors of both gates unlocked;
4. the other game's own press of the gate does nothing more (its slot stays at End);
5. the saves are unchanged.
6. the cutters in the other game: the mod's own copy (the game's are hidden there and have no clips of their own) is
   drawn while the cut plays, at the chain, playing a real clip (end frame > 0, the frame moving) in step with the
   chain's; hidden again once the cut is over.
Prints PASS / FAIL lines and "TCG n/m".
    python -I t_cut_gate.py [A|B] [here]       (the cutter; A. here: the bots already stand in a fresh Chapter2_1)"""
import json, os, subprocess, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import ch_start  # noqa: E402
import v8bots  # noqa: E402
from t_boss import saves  # noqa: E402

results = []
SPOT = (-12.5, -45.7, 163.5)
with open(os.path.join(HERE, "snip", "cutgate_state.lua"), encoding="utf-8") as f:
    STATE = f.read()
SLOT = ("local sc = sdk.call_native_func(sdk.get_native_singleton('via.SceneManager'), sdk.find_type_definition('via.SceneManager'), 'get_CurrentScene') "
        "local gate = sc:call('findGameObject(System.String)', 'sm81_154_FenceGate_00_DoubleDoor_CutOpen') "
        "local ch = gate:call('get_Transform'):call('get_Child') local r = 'no Fsm_KeyUse' "
        "while ch do local g = ch:call('get_GameObject') if g:call('get_Name') == 'Fsm_KeyUse' then "
        "local bt = g:call('getComponent(System.Type)', sdk.typeof('via.behaviortree.BehaviorTree')) "
        "r = 'slot to Success: ' .. tostring(pcall(bt.call, bt, 'setCurrentNode(System.String, System.UInt32, via.behaviortree.SetNodeInfo)', 'Success', 0, nil)) end "
        "ch = ch:call('get_Next') end return r")
PRESS = ("local sc = sdk.call_native_func(sdk.get_native_singleton('via.SceneManager'), sdk.find_type_definition('via.SceneManager'), 'get_CurrentScene') "
         "local gate = sc:call('findGameObject(System.String)', 'sm81_154_FenceGate_00_DoubleDoor_CutOpen') "
         "local pl = sdk.get_managed_singleton('app.PropsManager'):get_field('<Player>k__BackingField') "
         "local ch = gate:call('get_Transform'):call('get_Child') local r = 'no InteractNormal' "
         "while ch do local g = ch:call('get_GameObject') if g:call('get_Name') == 'InteractNormal' then "
         "local c = g:call('getComponent(System.Type)', sdk.typeof('app.InteractNormal')) "
         "r = 'pressed ' .. tostring(pcall(c.call, c, 'OnSuccessInteract', pl)) end ch = ch:call('get_Next') end return r")


def lua(c, code, t=15):
    ok, r = v8bots.lua(c, code, t)
    return str(r).strip()


def check(name, ok, info=""):
    results.append(bool(ok))
    print(("PASS " if ok else "FAIL ") + name + (": " + str(info) if info != "" else ""), flush=True)


def state(c):
    r = lua(c, STATE)
    try:
        return json.loads(r)
    except ValueError:
        return {"error": r[:200]}


def brief(s):
    keys = ("slot", "chain_node", "chain_drawn", "chain_clip", "chain_frame", "chain_end", "cutter_drawn", "l_state", "l_locked", "r_locked", "jacked", "event")
    return {k: (round(s[k], 1) if isinstance(s.get(k), float) else s.get(k)) for k in keys}


def done():
    print(f"TCG {sum(results)}/{len(results)}", flush=True)


def main(cutter="A", here=False):
    other = "B" if cutter == "A" else "A"
    before = saves()
    for c in (cutter, other):
        if not here and not ch_start.start(c, "Chapter2_1", "fps"):
            check(c + " in play", False)
            return done()
    time.sleep(6)
    for c in "AB":
        lua(c, "if coop8_skip_scene then pcall(coop8_skip_scene, 't_cut_gate') end return 1")
        print(c, lua(c, "return B.warp(%s, %s, %s)" % SPOT)[:40], flush=True)
    time.sleep(14)
    a, b = state(cutter), state(other)
    # 1.
    for c, s in ((cutter, a), (other, b)):
        check(f"before, {c}'s gate is untouched", s.get("slot") == "InteractCheck" and s.get("chain_drawn") is True and s.get("l_locked") is True
              and s.get("r_locked") is True, brief(s))
    if not all(results):
        return done()
    spot = (b["px"], b["py"], b["pz"])
    shots = os.environ.get("TCG_SHOTS")          # a folder: both games look at the chain, pictures 2.4 s and 3.9 s in
    if shots:
        os.makedirs(shots, exist_ok=True)
        with open(os.path.join(HERE, "snip", "_lookat.lua"), encoding="utf-8") as f:
            look = f.read()
        for c in "AB":
            lua(c, "LOOKAT = { %s, %s, %s } LOOKAT_STOP = false LOOKAT_TURNED = nil return 1" % (a.get("chain_x"), a.get("chain_y"), a.get("chain_z")))
            lua(c, look)
        time.sleep(2.5)
    shot_at = [2.4, 3.9]
    print(cutter, lua(cutter, SLOT), flush=True)
    # 2. the cut takes ~4.5 s
    t0, frames, taken, moved, slots, clip_end, a_event, a_cutter = time.time(), [], False, 0.0, set(), 0, False, False
    tools = []
    while time.time() - t0 < 16:
        b = state(other)
        el = time.time() - t0
        if "error" not in b:
            if (b.get("chain_end") or 0) > 0:
                frames.append((round(el, 1), round(b["chain_frame"])))
                clip_end = b["chain_end"]
            tl = b.get("tool")
            if isinstance(tl, dict) and tl.get("shown") is True:
                tools.append((round(el, 1), round(tl.get("frame") or -1), tl.get("end") or 0, round(b.get("chain_frame") or -1),
                              round(((tl.get("x", 0) - b.get("chain_x", 9e9)) ** 2 + (tl.get("y", 0) - b.get("chain_y", 9e9)) ** 2
                                     + (tl.get("z", 0) - b.get("chain_z", 9e9)) ** 2) ** 0.5, 2), tl.get("name")))
            taken = taken or b.get("jacked") is True or b.get("event") is True
            moved = max(moved, ((b["px"] - spot[0]) ** 2 + (b["py"] - spot[1]) ** 2 + (b["pz"] - spot[2]) ** 2) ** 0.5)
            slots.add(b.get("slot"))
            if b.get("slot") == "End" and el > 6:
                break
        if shots and shot_at and el >= shot_at[0]:
            for c in "AB":
                subprocess.run([sys.executable, "-I", os.path.join(HERE, "winshot.py"), c, os.path.join(shots, "%s_%.1f.png" % (c, shot_at[0])), "1"],
                               capture_output=True)
            shot_at.pop(0)
        if el < 4:
            s = state(cutter)
            a_event = a_event or s.get("jacked") is True
            a_cutter = a_cutter or s.get("cutter_drawn") is True
        time.sleep(0.25)
    time.sleep(2)
    a, b = state(cutter), state(other)
    early = [f for f in frames if f[0] <= 5.0 and 0 < f[1] < clip_end]
    check("the cutter's own event ran (its player in it, its cutters drawn)", a_event and a_cutter, brief(a))
    check("the other game's chain played the cut while it ran (a real clip, its frame moving)", len(early) >= 2 and early[-1][1] > early[0][1], frames[:8])
    check("the other game's own player was never taken by an event", not taken)
    check("or moved", moved < 0.5, round(moved, 2))
    check("the other game's slot was never set to Success", "Success" not in slots, sorted(str(x) for x in slots))
    # 3.
    for c, s in ((cutter, a), (other, b)):
        check(f"after, {c}'s slot is at End and its chain is gone", s.get("slot") == "End" and s.get("chain_drawn") is False, brief(s))
        check(f"and {c}'s gate is unlocked", s.get("l_locked") is False and s.get("r_locked") is False, brief(s))
    # 4.
    print(other, lua(other, PRESS), flush=True)
    time.sleep(3)
    b = state(other)
    check("the other game's own press of the gate changes nothing", b.get("slot") == "End" and b.get("jacked") is False and b.get("chain_drawn") is False, brief(b))
    # 6.
    mid = [t for t in tools if t[0] <= 5.5]
    check("the other game showed the cutters while the cut played: the mod's copy drawn in 3+ looks", len(mid) >= 3, tools[:8])
    check("playing a real clip: end frame > 0 and its frame moving", len(mid) >= 3 and all(t[2] > 0 for t in mid) and mid[-1][1] > mid[0][1],
          [(t[0], t[1], t[2]) for t in mid[:8]])
    check("in step with the chain: within 8 frames in every look", len(mid) >= 3 and all(abs(t[1] - t[3]) <= 8 for t in mid),
          [(t[1], t[3]) for t in mid[:8]])
    check("at the chain: within 0.05 m", len(mid) >= 3 and all(t[4] <= 0.05 for t in mid), [t[4] for t in mid[:8]])
    tl = b.get("tool")
    check("and its copy is hidden again once the cut is over", isinstance(tl, dict) and tl.get("shown") is False, tl)
    # 5.
    check("saves unchanged", saves() == before)
    done()


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 and sys.argv[1] in ("A", "B") else "A", "here" in sys.argv)
