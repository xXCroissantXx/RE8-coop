"""t_catch_up_live.py (dev only, no keys): a story step the guest missed comes back by itself.

Owner 2026-12-05: "there may be a story flag being missed can you implement an auto catch up feature so the friend is
always on the same page as the host". The guest asks the host where its story is ("storyask") every 90 s while nothing
is going on, and takes the steps it is behind on (coop8_join.lua, coop8_story_take); t_catch_up checks the rules, this
the whole way on the two bots:

1. the guest's game drops the host's next "flow <flow> <node>" event (a missed step: its handlers are wrapped);
2. the host's game steps that flow on by the game's own call (LevelFlowManager.sendNextNode);
3. the guest stays behind (checked), its handlers are put back;
4. within WAIT s the guest is on the host's node, through its own ask ("the host is on <node>, taking its steps").

Moves the host's story one step for good (the bots' saves are blocked; reload a save to undo).

    python -I t_catch_up_live.py [flow]       (default c02_1_BarnThirdHouse; both bots in play, roles set)
    python -I t_catch_up_live.py flow hold    (also: the guest's ask is due at once but "a scene is running" for
                                               HOLD s: its log says so after 60 s, then that it is free, then it asks)
"""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402

WAIT = 200
HOLD = 70
HOLD_ON = f"""XC_EV = XC_EV or coop8_event_running
XC_HOLD_UNTIL = os.clock() + {HOLD}
coop8_event_running = function(now) if os.clock() < XC_HOLD_UNTIL then return true end return XC_EV(now) end
coop8_join_state.story_ask_t = nil
return 'the guest sees a scene for {HOLD} s, its ask due now'"""
HOLD_OFF = "if XC_EV then coop8_event_running = XC_EV XC_EV = nil end return 'scene check back'"


def lua(c, code, t=20):
    ok, text = v8bots.lua(c, code, t)
    return text if ok else "ERR " + str(text)


def node(c, flow):
    return lua(c, f"return tostring((coop8_story_flows() or {{}})['{flow}'])").strip()


def role(c):
    return lua(c, "local J = coop8_join_state return tostring(J and J.role)").strip()


def log_since(c, t0):
    """The guest's log lines stamped at or after t0 (the stamps sort as text). An exact-second search found nothing
    when no line had t0's second, so the 2026-12-05 run read no lines and said "taken by the ask: False"."""
    path = os.path.join(v8bots.COPIES[c], "re2_framework_log.txt")
    with open(path, encoding="utf-8", errors="replace") as f:
        lines = f.read().splitlines()
    stamp = time.strftime("[%Y-%m-%d %H:%M:%S", time.localtime(t0))
    return "\n".join(l for l in lines if l.startswith("[20") and l[:len(stamp)] >= stamp)


QUIET = """local J, now = coop8_join_state or {}, os.clock()
local function b(v) return v and 1 or 0 end
return string.format('here=%d play=%d settled=%d pending=%d event=%d every=%s since_ask=%.0f',
    b(coop8_friend_pos and coop8_friend_pos(now) ~= nil),
    b(coop8_in_play and coop8_in_play()), b(coop8_settled and coop8_settled(now)),
    coop8_story_pending_count and coop8_story_pending_count() or -1,
    b(coop8_event_running and coop8_event_running(now)), tostring(J.story_every),
    J.story_ask_t and (now - J.story_ask_t) or -1)"""


def main(argv):
    sys.stdout.reconfigure(encoding="utf-8")
    flow = argv[1] if len(argv) > 1 else "c02_1_BarnThirdHouse"
    hold = len(argv) > 2 and argv[2] == "hold"
    roles = {c: role(c) for c in "AB"}
    guest = next((c for c in "AB" if roles[c] == "guest"), None)
    host = next((c for c in "AB" if roles[c] == "host"), None)
    if not guest or not host:
        print(f"FAIL roles {roles}: need a host and a guest"); return 1
    g0, h0 = node(guest, flow), node(host, flow)
    print(f"guest {guest}, host {host}; {flow}: guest {g0}, host {h0}")
    if g0 != h0 or not g0.isdigit():
        print("FAIL the two aren't on the same step to start with"); return 1
    t0 = time.time()
    # 1. the guest drops the host's next step of this flow
    print(lua(guest, f"""
XC_REAL = XC_REAL or coop8_event_handlers
local real, wrapped = XC_REAL, {{}}
for i, h in ipairs(real) do
    wrapped[i] = function(text, ...)
        if type(text) == "string" and text:find("^flow {flow} ") then XC_DROPPED = (XC_DROPPED or 0) + 1 return end
        return h(text, ...)
    end
end
XC_DROPPED = 0
coop8_event_handlers = wrapped
return "the guest drops '{flow}' steps now (" .. #wrapped .. " handlers)"
"""))
    try:
        # 2. the host steps the flow on
        print(lua(host, f"local m = sdk.get_managed_singleton('app.LevelFlowManager') return tostring(pcall(m.call, m, 'sendNextNode', '{flow}'))"))
        h1 = h0
        for _ in range(15):
            time.sleep(1)
            h1 = node(host, flow)
            if h1 != h0:
                break
        if h1 == h0:
            print(f"FAIL the host's {flow} didn't move from {h0}"); return 1
        time.sleep(4)
        g1 = node(guest, flow)
        dropped = lua(guest, "return tostring(XC_DROPPED)").strip()
        print(f"host on {h1}; guest still on {g1} ({dropped} step events dropped)")
        if g1 != g0:
            print("FAIL the guest followed anyway: the drop didn't hold"); return 1
    finally:
        # 3. the guest's handlers back
        print(lua(guest, "if XC_REAL then coop8_event_handlers = XC_REAL XC_REAL = nil end return 'handlers back: ' .. #coop8_event_handlers"))
    if hold:
        print(lua(guest, HOLD_ON))
    t1 = time.time()
    # 4. the guest catches up by its own ask
    # (the guest's "quiet" (coop8_join.lua guest_step) printed as it changes: what held its ask, 2026-12-05 run)
    g2, last_q = g1, None
    while time.time() - t1 < WAIT:
        time.sleep(3)
        g2 = node(guest, flow)
        q = lua(guest, QUIET).strip()
        key = q.rsplit(" since_ask=", 1)[0]
        if key != last_q:
            print(f"   {time.time() - t1:5.0f} s  guest {q}")
            last_q = key
        if g2 == h1:
            break
    took = time.time() - t1
    if hold:
        print(lua(guest, HOLD_OFF))
    lines = [l for l in log_since(guest, t0).splitlines()
             if "taking its steps" in l or "behind the host" in l or "story check" in l or ("coop8_story" in l and flow in l)]
    for l in lines[-6:]:
        print("   guest log:", l[:200])
    took_by_ask = any(f"{flow}: the host is on {h1}, taking its steps" in l for l in lines)
    if hold:
        i_held = next((i for i, l in enumerate(lines) if "story check held 6" in l and "a scene is running" in l), None)
        i_free = next((i for i, l in enumerate(lines) if "story check free again" in l), None)
        i_took = next((i for i, l in enumerate(lines) if "taking its steps" in l), None)
        if None in (i_held, i_free, i_took) or not (i_held < i_free < i_took) or took < HOLD:
            print(f"FAIL the hold: held line {i_held}, free line {i_free}, taken line {i_took}, {took:.0f} s"); return 1
    if g2 == h1 and took_by_ask:
        print(f"PASS the guest caught up {flow} {g1} -> {h1} by its own ask, {took:.0f} s after the miss"
              + (f" (held {HOLD} s by a scene: logged, then free, then asked)" if hold else "")); return 0
    print(f"FAIL the guest is on {g2}, the host on {h1} after {took:.0f} s (taken by the ask: {took_by_ask})")
    return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))
