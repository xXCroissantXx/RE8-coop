"""t_snap_split.py (dev test, two bots): a big fight's snapshots keep coming over a bad connection, with no stalls.
Release notes v0.5.6, "still open": in a big fight (many lycans' "e" lines, up to 3000 bytes) a snapshot is over the
1200 bytes Village's Steam sends as a quick packet (legacy P2P); bigger ones go reliably, in order, so one lost packet
held back every snapshot after it until it was sent again, and the lycans hitched.
Over Steam only: the bots' test link sent big snapshots as quick packets. Since 2026-12-02 its simulation (udpSim)
treats a packet over 1200 bytes as Steam does (CoopNet.SimReliable).
A's link is made bad for the test (CoopNet's udpSim: LAT_MS each way +/- JIT_MS, LOSS_PCT percent of packets lost,
each loss of a reliable one costing a resend; the plugin is reloaded for it, and put back after). B pads its
snapshots to PAD bytes with lines no script reads ("zpad <n> ...", then "zpad_end <count>"), as a big fight's lines
would. For WATCH s, A notes when each new snapshot comes in, and whether all of its pad lines are there.
PASS: B's snapshots are over 1200 bytes; A gets at least 9 a second (B sends ~12.5); at most 3 a minute come more than
GAP_S after the one before (a stall: with quick packets that takes 4 lost in a row) through the link's doing; none comes
in cut short. Each stall is put down to B's game pausing (no snapshot made for half of it), A's game pausing (one frame
that long) or the link; the bots' games (two in the background on one PC) sometimes pause for a second: not the link.

    python -I t_snap_split.py [watch seconds]
"""
import json, os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402
WATCH = 60.0                                 # seconds measured (the first argument)
LAT_MS, JIT_MS, LOSS_PCT = 150, 10, 5        # a resend costs max(0.2 s, 2 x latency) = 0.3 s here
PAD = 2800
GAP_S = 0.35


def lua(c, code, t=15):
    ok, r = v8bots.lua(c, code, t)
    return (str(r) if ok else "ERR " + str(r)).strip()


# The provider and handler registered below call T_SNAP_OUT_FN / T_SNAP_IN_FN, set again on every run: a changed test
# takes effect without restarting the bots' scripts. (Up to 2026-12-02 the code was registered itself, as T_SNAP_PAD /
# T_SNAP_RX; that old code stays registered on bots that ran it, idle while T_SNAP_PAD is 0 and T_SNAP_RX.on false.)
PAD_LUA = r"""
T_SNAP_PAD = 0
T_SNAP_OUT = { pad = %d, t = {} }
T_SNAP_OUT_FN = function(now)
    local O = T_SNAP_OUT
    if not O or O.pad <= 0 then return nil end
    if #O.t < 20000 then O.t[#O.t + 1] = now end
    local out, n, i = {}, 0, 0
    while n < O.pad do
        i = i + 1
        local l = string.format("zpad %%03d %%s", i, string.rep("x", 90))
        out[#out + 1] = l
        n = n + #l + 1
    end
    out[#out + 1] = "zpad_end " .. i
    return out
end
if not T_SNAP_OUT_ON then
    T_SNAP_OUT_ON = true
    coop8_snapshot_providers[#coop8_snapshot_providers + 1] = function(now) if T_SNAP_OUT_FN then return T_SNAP_OUT_FN(now) end end
end
return tostring(T_SNAP_OUT.pad)
"""
MEASURE_LUA = r"""
if T_SNAP_RX then T_SNAP_RX.on = false end
T_SNAP_IN = { t = {}, s = {}, bad = 0, on = true }
T_SNAP_IN_FN = function(lines, t, now)
    local R = T_SNAP_IN
    if not (R and R.on) then return end
    local n, last = 0, nil
    for _, l in ipairs(lines) do
        if l:sub(1, 5) == "zpad " then n = n + 1
        elseif l:sub(1, 9) == "zpad_end " then last = tonumber(l:sub(10)) end
    end
    if last then
        R.t[#R.t + 1] = now
        R.s[#R.s + 1] = t or 0
        if n ~= last then R.bad = R.bad + 1 end
    end
end
if not T_SNAP_IN_ON then
    T_SNAP_IN_ON = true
    coop8_snapshot_handlers[#coop8_snapshot_handlers + 1] = function(lines, t, now) if T_SNAP_IN_FN then T_SNAP_IN_FN(lines, t, now) end end
end
-- A's own long frames (its game pausing), as { from, to } on the clock the handler's "now" is (os.clock)
T_SNAP_FRAMES = { long = {}, on = true }
T_SNAP_FRAME_FN = function()
    local F = T_SNAP_FRAMES
    if not (F and F.on) then return end
    local now = os.clock()
    if F.last and now - F.last > 0.1 and #F.long < 5000 then F.long[#F.long + 1] = { F.last, now } end
    F.last = now
end
if not T_SNAP_FRAME_ON then
    T_SNAP_FRAME_ON = true
    re.on_frame(function() if T_SNAP_FRAME_FN then T_SNAP_FRAME_FN() end end)
end
return "on"
"""
# 8 numbers, then each stall as "<A's wait>:<B's clock between the two snapshots>:<B's clock at the first>:<A's longest
# frame in the wait>" (or "-")
STATS_LUA = r"""
local R, F = T_SNAP_IN, T_SNAP_FRAMES
if not R then return "none" end
local function a_pause(w0, w1)
    local most = 0
    for _, f in ipairs(F and F.long or {}) do
        local o = math.min(f[2], w1) - math.max(f[1], w0)
        if o > most then most = o end
    end
    return most
end
local over, mx, b1, b2, b3, long = 0, 0, 0, 0, 0, {}
for i = 2, #R.t do
    local d = R.t[i] - R.t[i - 1]
    if d > %f then
        over = over + 1
        long[#long + 1] = string.format("%%.3f:%%.3f:%%.3f:%%.3f", d, R.s[i] - R.s[i - 1], R.s[i - 1], a_pause(R.t[i - 1], R.t[i]))
    end
    if d > mx then mx = d end
    if d <= 0.1 then b1 = b1 + 1 elseif d <= 0.2 then b2 = b2 + 1 elseif d <= %f then b3 = b3 + 1 end
end
local dur = #R.t > 1 and (R.t[#R.t] - R.t[1]) or 0
return string.format("%%d %%.2f %%d %%.3f %%d %%d %%d %%d %%s", #R.t, dur, over, mx, R.bad, b1, b2, b3,
    #long > 0 and table.concat(long, ",") or "-")
"""
# On B: how many snapshots it made between two of its clock times, and its longest pause between them
TX_LUA = r"""
local tx, t0, t1 = T_SNAP_OUT and T_SNAP_OUT.t or {}, %f, %f
local n, prev, gap = 0, t0, 0
for _, x in ipairs(tx) do
    if x > t0 + 1e-4 and x < t1 - 1e-4 then n = n + 1; if x - prev > gap then gap = x - prev end; prev = x end
end
if t1 - prev > gap then gap = t1 - prev end
return string.format("%%d %%.3f", n, gap)
"""


def explain(stalls):
    """Each stall on A: B's game pausing (no snapshot made for half the stall or more), A's game pausing (one frame
    that long), or the link (B's snapshots in between lost or held back). Returns how many were the link's."""
    link = 0
    for s in stalls.split(","):
        try:
            wait, between, t0, a_pause = (float(x) for x in s.split(":"))
        except ValueError:
            continue
        r = lua("B", TX_LUA % (t0, t0 + between)).split()
        made, b_pause = (int(r[0]), float(r[1])) if len(r) == 2 else (-1, -1.0)
        if b_pause >= wait / 2:
            why = "B's game paused: it made no snapshot for %.2f s" % b_pause
        elif a_pause >= wait / 2:
            why = "A's game paused: one frame took %.2f s" % a_pause
        else:
            link += 1
            why = "the link: none of the %d B made in between came in whole (pauses: B %.2f s, A %.2f s)" % (made, b_pause, a_pause)
        print("  stall %.2f s: %s" % (wait, why))
    return link


def plugin_path(c):
    return os.path.join(v8bots.COPIES[c], "reframework", "plugins", "source", "CoopNet.cs")


def log_path(c):
    return os.path.join(v8bots.COPIES[c], "re2_framework_log.txt")


def log_since(c, mark):
    with open(log_path(c), "rb") as f:
        f.seek(mark)
        return f.read().decode("utf-8", "replace")


def reload_plugin(c):
    """Touch the plugin's source: REFramework compiles it again and restarts it (reading its config again)."""
    mark = os.path.getsize(log_path(c))
    os.utime(plugin_path(c))
    end = time.time() + 40
    while time.time() < end:
        if "[CoopNet] started" in log_since(c, mark):
            return mark
        time.sleep(0.5)
    return None


def linked(c):
    return lua(c, "return tostring(coop8_friend_pos and coop8_friend_pos(os.clock()) ~= nil)") == "true"


def main():
    for c in "AB":
        if not linked(c):
            print("SKIP %s doesn't see its friend: start both and link them first" % c)
            return 2
    cfg_path = os.path.join(v8bots.data_dir("A"), "coopnet_config.json")
    with open(cfg_path, "rb") as f:
        cfg_orig = f.read()
    cfg = json.loads(cfg_orig.decode("utf-8-sig"))
    cfg.update({"udpSim": True, "simLatencyMs": LAT_MS, "simJitterMs": JIT_MS, "simLossPct": LOSS_PCT})
    try:
        with open(cfg_path, "w", encoding="utf-8") as f:
            json.dump(cfg, f, indent=2)
        mark = reload_plugin("A")
        if mark is None:
            print("SKIP A's plugin didn't start again after its config changed")
            return 2
        end = time.time() + 30
        while time.time() < end and not linked("A"):
            time.sleep(1)
        # B's game freezes for about a second soon after A's plugin starts again (bots 2026-12-02: 1.1 s, 1.3 s after
        # the reload; A's own for 1.2 s while it compiles): let that pass before measuring
        time.sleep(6)
        print("B pads its snapshots to", lua("B", PAD_LUA % PAD), "bytes")
        time.sleep(2)
        size = lua("B", "return tostring(#(coop8_snap_text or ''))")
        sim = [l[l.find("udp link"):] for l in log_since("A", mark).splitlines() if "udp link simulation on" in l]
        print("B's snapshot:", size, "bytes | A's link:", sim[-1] if sim else "(simulation not seen in A's log)")
        if not sim:
            print("SKIP A's link simulation isn't on")
            return 2
        if not size.isdigit() or int(size) <= 1200:
            print("SKIP B's snapshots aren't over 1200 bytes (%s)" % size)
            return 2
        st_b0, st_a0 = v8bots.read_status("B"), v8bots.read_status("A")
        print("A measures:", lua("A", MEASURE_LUA))
        time.sleep(WATCH)
        r = lua("A", STATS_LUA % (GAP_S, GAP_S)).split()
        st_b1, st_a1 = v8bots.read_status("B"), v8bots.read_status("A")
        if len(r) != 9:
            print("FAIL no numbers from A: %s" % r)
            return 1
        n, dur, over, mx, bad, b1, b2, b3 = int(r[0]), float(r[1]), int(r[2]), float(r[3]), int(r[4]), int(r[5]), int(r[6]), int(r[7])
        rate = (n - 1) / dur if dur > 0 else 0

        def delta(a, b, k):
            try:
                return int(b.get(k, 0)) - int(a.get(k, 0))
            except ValueError:
                return "?"
        print("A got %d snapshots in %.1f s (%.1f a second); gaps: %d up to 0.1 s, %d up to 0.2 s, %d up to %.2f s, %d over, "
              "longest %.0f ms; cut short: %d" % (n, dur, rate, b1, b2, b3, GAP_S, over, mx * 1000, bad))
        extra = " ".join("%s+%s" % (k, delta(st_b0, st_b1, k)) for k in ("snapSent", "snapParts") if k in st_b1)
        print("B sent:", extra, "| A:", " ".join("%s+%s" % (k, delta(st_a0, st_a1, k)) for k in ("snapRecv", "snapJoined", "snapLost") if k in st_a1))
        link = explain(r[8]) if r[8] != "-" else 0
        per_min = link * 60.0 / dur if dur > 0 else 0       # a game pausing isn't the link's doing
        print("stalls the link caused: %d (%.1f a minute)" % (link, per_min))
        fails = []
        if rate < 9:
            fails.append("A got %.1f snapshots a second (want 9 or more)" % rate)
        if per_min > 3:
            fails.append("%.1f stalls a minute over %.2f s from the link (want 3 at most)" % (per_min, GAP_S))
        if bad:
            fails.append("%d snapshots came in cut short" % bad)
        if fails:
            print("FAIL " + "; ".join(fails))
            return 1
        print("PASS a big fight's snapshots over a bad link: %.1f a second, %.1f stalls a minute from the link, none cut short"
              % (rate, per_min))
        return 0
    finally:
        lua("B", "T_SNAP_PAD = 0 if T_SNAP_OUT then T_SNAP_OUT.pad = 0 end return 'pad off'")
        lua("A", "if T_SNAP_IN then T_SNAP_IN.on = false end if T_SNAP_FRAMES then T_SNAP_FRAMES.on = false end return 'off'")
        with open(cfg_path, "wb") as f:
            f.write(cfg_orig)
        print("A's link put back:", "reloaded" if reload_plugin("A") is not None else "NOT RELOADED - touch its CoopNet.cs")


if __name__ == "__main__":
    if len(sys.argv) > 1:
        WATCH = float(sys.argv[1])
    sys.exit(main())
