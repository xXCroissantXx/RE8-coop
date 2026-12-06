"""t_ev_reliable.py (dev test, two bots): events get through when the link's reliable channel doesn't.
Playtest 2026-12-05: for the friend's whole first session, nothing the friend's game sent reliably reached the owner's
(its look, its knife, its joins: ~1900 events), while its quick packets (its moves, its snapshots) kept coming and the
owner's events reached the friend. Both games had dropped and made again their Steam link as the lobby formed.
Here both bots' links (CoopNet's udpSim) lose LOSS_PCT percent of quick packets, delay them LAT_MS +/- JIT_MS, and
lose every packet Steam would send reliably (simKillReliable). Each bot then sends N numbered events in one burst.
PASS: each bot gets all N of the other's, in order, none twice, within WAIT s.
The bots get this repo's CoopNet.cs, and their links are put back afterwards.

    python -I t_ev_reliable.py [N]
"""
import json, os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402
from t_snap_split import lua, linked, plugin_path, reload_plugin  # noqa: E402
from t_snap_compat import put_plugin  # noqa: E402
REPO = os.path.dirname(os.path.dirname(HERE))
N = int(sys.argv[1]) if len(sys.argv) > 1 else 300
LAT_MS, JIT_MS, LOSS_PCT = 80, 30, 20
WAIT = 40.0

ARM_LUA = r"""
T_EVR = { got = {}, on = true, tag = "%s" }
T_EVR_FN = function(text)
    local R = T_EVR
    if not (R and R.on) then return end
    local tag, i = text:match("^ztest (%%S+) (%%d+)$")
    if tag == R.tag then R.got[#R.got + 1] = tonumber(i) end
end
if not T_EVR_ON then
    T_EVR_ON = true
    coop8_event_handlers[#coop8_event_handlers + 1] = function(text) if T_EVR_FN then T_EVR_FN(text) end end
end
return "armed"
"""
SEND_LUA = r"""
local t = {}
for i = 1, %d do t[i] = "ztest %s " .. i end
return tostring(coop8_send_events(t))
"""
# got, twice, out of order, missing
COUNT_LUA = r"""
local R = T_EVR
if not R then return "none" end
local seen, dup, order, missing = {}, 0, 0, 0
for k, i in ipairs(R.got) do
    if seen[i] then dup = dup + 1 end
    seen[i] = true
    if k > 1 and i ~= R.got[k - 1] + 1 then order = order + 1 end
end
for i = 1, %d do if not seen[i] then missing = missing + 1 end end
return string.format("%%d %%d %%d %%d", #R.got, dup, order, missing)
"""
KEYS = ("evSent", "evRecv", "simKilled", "evE2Sent", "evResent", "evAcked", "evDup", "evExpired", "evE1Sent")


def cfg_path(c):
    return os.path.join(v8bots.data_dir(c), "coopnet_config.json")


def counts(c):
    r = lua(c, COUNT_LUA % N).split()
    return [int(x) for x in r] if len(r) == 4 else None


def main():
    for c in "AB":
        if not linked(c):
            print("SKIP %s doesn't see its friend: start both and link them first" % c)
            return 2
    with open(os.path.join(REPO, "reframework", "plugins", "source", "CoopNet.cs"), "rb") as f:
        repo_plugin = f.read()
    orig = {}
    for c in "AB":
        with open(cfg_path(c), "rb") as f:
            orig[c] = f.read()
    try:
        for c in "AB":
            cfg = json.loads(orig[c].decode("utf-8-sig"))
            cfg.update({"udpSim": True, "simLatencyMs": LAT_MS, "simJitterMs": JIT_MS, "simLossPct": LOSS_PCT,
                        "simKillReliable": True})
            with open(cfg_path(c), "w", encoding="utf-8") as f:
                json.dump(cfg, f, indent=2)
            with open(plugin_path(c), "rb") as f:
                same = f.read() == repo_plugin
            ok = reload_plugin(c) is not None if same else put_plugin(c, repo_plugin)
            if not ok:
                print("SKIP %s's plugin didn't start again with the bad link" % c)
                return 2
        end = time.time() + 30
        while time.time() < end and not (linked("A") and linked("B")):
            time.sleep(1)
        time.sleep(6)      # each plugin hears the other say what it can do (every 2 s)
        tag = str(int(time.time()))
        print("receivers:", lua("A", ARM_LUA % tag), lua("B", ARM_LUA % tag))
        s0 = {c: v8bots.read_status(c) for c in "AB"}
        print("sent: A", lua("A", SEND_LUA % (N, tag)), "| B", lua("B", SEND_LUA % (N, tag)))
        t0 = time.time()
        got = {}
        while time.time() - t0 < WAIT:
            got = {c: counts(c) for c in "AB"}
            if all(g and g[0] >= N for g in got.values()):
                break
            time.sleep(1)
        took = time.time() - t0
        time.sleep(2)
        got = {c: counts(c) for c in "AB"}
        s1 = {c: v8bots.read_status(c) for c in "AB"}

        def delta(c, k):
            try:
                return str(int(s1[c].get(k, 0)) - int(s0[c].get(k, 0)))
            except ValueError:
                return "?"
        fails = []
        for c, other in (("A", "B"), ("B", "A")):
            g = got[c]
            stats = " ".join("%s+%s" % (k, delta(c, k)) for k in KEYS if k in s1[c])
            print("%s got %s of %s's %d events (twice, out of order, missing: %s) | %s" % (
                c, g[0] if g else "?", other, N, " ".join(str(x) for x in g[1:]) if g else "?", stats))
            if not g:
                fails.append("no numbers from %s" % c)
            elif g[0] != N or g[1] or g[2] or g[3]:
                fails.append("%s got %d of %d (%d twice, %d out of order, %d missing)" % (c, g[0], N, g[1], g[2], g[3]))
        if fails:
            print("FAIL " + "; ".join(fails))
            return 1
        print("PASS %d events each way over a link that loses %d%% of quick packets and every reliable one: all in, in "
              "order, none twice, in %.1f s" % (N, LOSS_PCT, took))
        return 0
    finally:
        for c in "AB":
            lua(c, "if T_EVR then T_EVR.on = false end return 'off'")
            with open(cfg_path(c), "wb") as f:
                f.write(orig[c])
            print("%s's link put back:" % c, "reloaded" if reload_plugin(c) is not None else "NOT RELOADED - touch its CoopNet.cs")


if __name__ == "__main__":
    sys.exit(main())
