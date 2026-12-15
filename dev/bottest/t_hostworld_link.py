"""t_hostworld_link.py (dev test, two bots in play): the host's world over a bad connection (CoopNet.cs udpSim: 80 ms,
30 ms jitter, 10% lost both ways) comes whole; over a dead one the guest is told and nothing changes for it."""
import json, os, shutil, sys, time
from hwlib import *  # noqa: F401,F403
import load_slot
SRC = os.path.join(sp.PROJECT, "reframework", "plugins", "source", "CoopNet.cs")


def sim(cs, on=None):
    """the bots' test link: on = (latency, jitter, loss %), or None: as always. The plugin starts again with it."""
    for c in cs:
        d = sp.COPIES[c]["dir"]
        p = os.path.join(d, "reframework", "data", "coopnet_config.json")
        cfg = json.load(open(p, encoding="utf-8"))
        for k in ("udpSim", "simLatencyMs", "simJitterMs", "simLossPct"):
            cfg.pop(k, None)
        if on:
            cfg.update(udpSim=True, simLatencyMs=on[0], simJitterMs=on[1], simLossPct=on[2])
        json.dump(cfg, open(p, "w", encoding="utf-8"), indent=2)
        t = os.path.join(d, "reframework", "plugins", "source", "CoopNet.cs")
        shutil.copy2(SRC, t + ".new")
        os.utime(t + ".new")
        os.replace(t + ".new", t)
    time.sleep(9)


before = saves()
load_slot.main("A", "3")
lua("A", "BOT_WALK.follow2 = false return 1")
lua("B", "BOT_WALK.follow2 = false coop8_join_state.role = 'host' return 1")
try:
    sim("AB", (80, 30, 10))
    lua("A", "coop8_join_state.role, coop8_join_state.phase = 'guest', nil return 1")
    s0, t = info("A")["swaps"], time.time()
    print("asked:", lua("A", "return coop8_hostworld_load_now('Bot B')"))
    ok = until("A", "return tostring(coop8_hostworld.q == nil)", 90, every=0.2)
    print(f"bad link: {time.time() - t:.1f} s", lua("A", "return (fs.read('coopnet_world_state.txt') or ''):gsub('%s+', ' ')"))
    ok = into_play("A", swaps=s0 + 1) and ok
    a = info("A")
    check("bad link: in the host's world", ok and a["borrowed"] and a["swaps"] == s0 + 1, a["msg"])
    load_slot.main("A", "3")
    lua("A", "BOT_WALK.follow2 = false return 1")
    sim("A", (0, 0, 100))
    lua("A", "coop8_join_state.role, coop8_join_state.phase = 'guest', nil return 1")
    # (the link goes just after the ask: our game still believes in the friend then)
    print("asked:", lua("A", "local f = coop8_friend_pos coop8_friend_pos = function() return Vector3f.new(0, 0, 0) end "
                             "local r = coop8_hostworld_load_now('Bot B') coop8_friend_pos = f return r"))
    check("dead link: asked", info("A")["waiting"])
    ok = until("A", "return tostring(coop8_hostworld.q == nil)", 100)
    a = info("A")
    print(lua("A", "return 'why: ' .. tostring(coop8_join_state.msg_force)"))
    print("dead link:", a["msg"])
    check("dead link: still in its own game", ok and a["play"] and not a["borrowed"] and a["swaps"] == s0 + 1, a)
finally:
    sim("AB")
check("the link is back", until("A", "return tostring(coop8_friend_pos(os.clock()) ~= nil)", 40))
check("saves unchanged", saves() == before)
sys.exit(done("THWL"))
