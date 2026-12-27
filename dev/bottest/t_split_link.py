"""t_split_link.py (dev): the second player's link switched on and off in a running game (CoopNet "split on" / "split off"). A is an ordinary
game with a Steam session (invite only), B player 2's copy (fresh_split.sh, not switched on: COOP8_SPLIT_OFF=1). python -I -X utf8 t_split_link.py"""
import hashlib, os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import v8bots  # noqa: E402
bad = []


def ok(what, good, more=""):
    print("PASS" if good else "FAIL", what, more, flush=True)
    good or bad.append(what)


def read(c, name):
    for _ in range(20):
        try:
            return open(os.path.join(v8bots.data_dir(c), name), encoding="utf-8", errors="replace").read()
        except OSError:
            time.sleep(0.05)
    return ""


def kv(c, name): return dict(l.split("=", 1) for l in read(c, name).splitlines() if "=" in l)
def net(c, text): return v8bots.lua(c, f"return tostring(coop8_net_command('{text}'))")


def till(f, secs):
    t = time.time()
    while time.time() - t < secs:
        if f(): return time.time() - t
        time.sleep(0.1)
    return None


def st(c): return kv(c, "coopnet_status.txt")
def se(c): return kv(c, "coopnet_session.txt")


cfgfile = os.path.join(v8bots.data_dir("A"), "coopnet_config.json")
before = hashlib.md5(open(cfgfile, "rb").read()).hexdigest()
me = st("A").get("steamSelf")
two = str(int(me) + 2 ** 32)
net("A", "session host invite")
ok("A hosts over Steam", till(lambda: se("A").get("state") == "hosting", 15) is not None, se("A").get("type"))
lobby = se("A").get("lobby")
for n in (1, 2):
    net("A", "split on")
    t = till(lambda: se("A").get("peer") == two and se("B").get("peer") == me, 12)
    ok(f"{n}: on, and linked", t is not None and t < 6, f"{t and round(t, 1)} s")
    a, b, sa = se("A"), se("B"), st("A")
    ok(f"{n}: player 1 hosts, player 2 is in", (a.get("state"), a.get("type"), b.get("state"), a.get("max")) == ("hosting", "local", "joined", "2"), str((a.get("state"), a.get("type"), b.get("state"), a.get("max"))))
    ok(f"{n}: the status says so", (sa.get("mode"), sa.get("split"), sa.get("peer")) == ("local", "1", "127.0.0.1:27792"), str((sa.get("mode"), sa.get("split"), sa.get("peer"))))
    # (movement only goes out in play: t_split_live.py)
    names = v8bots.lua("A", f"return tostring(coop8_lobby_friend_name('{two}')) .. ' ' .. tostring(coop8_friend_count and coop8_friend_count() or '?')")[1]
    print("     A calls them", names)
    net("A", "split off")
    t = till(lambda: st("A").get("mode") == "steam" and se("A").get("state") == "hosting" and se("A").get("type") == "invite", 15)
    now = se("A").get("lobby")
    ok(f"{n}: off, Steam's session is back", t is not None and now != lobby and now not in (None, "-", "0"), f"{t and round(t, 1)} s"); lobby = now
    ok(f"{n}: player 2 sees them gone", till(lambda: se("B").get("state") == "joining", 12) is not None, se("B").get("state"))
net("A", "session leave")
ok("the settings file is untouched", hashlib.md5(open(cfgfile, "rb").read()).hexdigest() == before)
for c in "AB":
    log = open(os.path.join(v8bots.data_dir(c), "..", "..", "re2_framework_log.txt"), encoding="utf-8", errors="replace").read()
    e = [l for l in log.splitlines() if "coop8" in l.lower() and "rror" in l and "Running script" not in l]
    ok(f"{c}: no errors", not e, " | ".join(e[:3])[:300])
print("PASS" if not bad else f"FAIL {len(bad)}", "split link"); sys.exit(bool(bad))
