"""t_nosave_soak.py (dev test, two bots in play, linked; NOTHING IS WRITTEN: the save guard is on): a guest (A) with no save at all
for an hour or so. The host (B) goes from chapter to chapter; the guest follows, in turn, by joining from the main menu, by dying and
Restart, and from the F9 menu. In every chapter: checkpoints (none may be written), the guest's own Lei, its view, no host statistics.
    python -I t_nosave_soak.py [rounds, 18] [tps] [on]      (in the background, to a file: about 3 min a round)
on: then both play on from Chapter 1 into Chapter 2_1 (the story pushed on with the game's own "next", ff.py), up to 25 min.
A's game is made to find no saves (snip/ns_hide.lua: what it reads back, not the disk)."""
import os, re, sys, threading, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hwlib import *  # noqa: F401,F403
import ch_start, ff, winshot
from soak_lib import *  # noqa: F401,F403

ARGS = sys.argv[1:]
N = int(next((a for a in ARGS if a.isdigit()), "18"))
CHS = ["slot3", "Chapter2_3", "Chapter3_1", "slot4", "Chapter2_5", "Chapter1", "Chapter2_6", "Chapter3_2", "Chapter2_4", "Chapter2_7"]
WAYS = ["menu", "restart", "f9"]
STATS = """local secs, list = coop8_hostworld_snapshot() local r = 'none'
for _, s in ipairs(secs) do if s:get_type_definition():get_full_name() == 'app.GameRecordManager.SaveData' then r = tostring(s:get_field('UnlockWorks'):call('get_Count')) end end
list:call('Clear') return r"""
def play_on():
    """one long stay: the newer copies that come by themselves, the game's own chapter change, then a death"""
    print("== playing on from Chapter 1", flush=True)
    if not need("on", "the host starts there", host_to("Chapter1")):
        return
    s = follow("menu", "on")
    if not need("on", "in the host's world", into_play("A", 150, swaps=s + 1) and info("A")["borrowed"], info("A")):
        return
    lua("A", "BOT_WALK.follow2 = true BOT_GOD_ON, coop8_revive_off = true, false CSK.w = {} return 1")
    texts, seen, out, t = set(), "", False, time.time()
    # (in this process, one request at a time: as a program of its own, ff.py and this loop overwrote each other's requests
    #  to the games, and ff.py gave up in its first second, "B doesn't answer", 2026-12-16)
    lock, plain = threading.Lock(), v8bots.lua

    def one_at_a_time(*a, **k):
        with lock:
            return plain(*a, **k)
    v8bots.lua = one_at_a_time
    p = threading.Thread(target=ff.main, args=(["", "c02_1_Main", "100"],), daemon=True)
    p.start()
    while time.time() - t < 1600 and (p.is_alive() or time.time() - t < 660):
        if {"A", "B"} - set(sp.copy_pids()):
            need("on", "both games still run", False); return
        a, b = info("A"), info("B")
        texts.add(a.get("text_t"))
        now = f"A {a.get('chapter')} B {b.get('chapter')} borrowed {a.get('borrowed')}"
        if now != seen:
            print(f"   {time.time() - t:5.0f} s  {now}", flush=True); seen = now
        if not out and not need("on", "still in the host's world", a.get("borrowed") is not False, a.get("chapter")):
            out = True                                       # (said once)
        time.sleep(10)
    a, b = info("A"), info("B")
    print(f"   played on {(time.time() - t) / 60:.0f} min, {len(texts)} copies of the world here, checkpoints [{lua('A', 'return table.concat(CSK.w, string.char(44))')}], {mem()}", flush=True)
    need("on", "the same chapter", a.get("chapter") == b.get("chapter"), (a.get("chapter"), b.get("chapter")))
    need("on", "another chapter than at the start", a.get("chapter") != "Chapter1", a.get("chapter"))
    need("on", "newer copies came by themselves", len(texts) >= 2, len(texts))
    need("on", "no checkpoint written", "true" not in lua("A", "return table.concat(CSK.w, ',')"))
    lua("A", "BOT_WALK.follow2 = false return 1")
    lua("A", MONEY % 4242); time.sleep(3)
    s = follow("restart", "on")
    ok = into_play("A", 150, swaps=s + 1); time.sleep(5)
    a, b = info("A"), info("B")
    need("on", "Restart: in the host's world", ok and a.get("borrowed"), a)
    need("on", "  the host's chapter", a.get("chapter") == b.get("chapter"), (a.get("chapter"), b.get("chapter")))
    need("on", "  its own Lei", a.get("money") == 4242, (a.get("money"), b.get("money")))


before, err0 = saves(), errors()
watch()
t00, done_rounds = time.time(), 0
try:
    lei = None
    for r in range(1, N + 1):
        ch, way = CHS[(r - 1) % len(CHS)], WAYS[(r - 1) % len(WAYS)]
        t = time.time()
        print(f"== round {r}: {ch}, {way}", flush=True)
        if {"A", "B"} - set(sp.copy_pids()):
            need(r, "both games run", False); break
        if not need(r, "the host starts there", host_to(ch)):
            continue
        lua("A", "NJ_SAID = '' return 1")
        bag0 = lua("A", BAG) if way != "menu" else None
        s = follow(way, r)
        ok = into_play("A", 150, swaps=s + 1)
        if {"A", "B"} - set(sp.copy_pids()):
            need(r, "both games still run", False); break
        lua("A", "BOT_WALK.follow2 = false BOT_GOD_ON, coop8_revive_off = true, false return 1")
        time.sleep(6)
        a, b, sa, sb = info("A"), info("B"), ch_start.state("A"), ch_start.state("B")
        if not need(r, "in the host's world", ok and a.get("borrowed") and a["swaps"] == s + 1, (a.get("msg"), lua("A", "return tostring(NJ_SAID)")[-160:])):
            winshot.main(["", "A", f"results/nss_{r}_A.png"])
            continue
        d = ((a["x"] - b["x"]) ** 2 + (a["y"] - b["y"]) ** 2 + (a["z"] - b["z"]) ** 2) ** .5
        need(r, "at the host's place", d < 6, f"{d:.1f} m")
        need(r, "the host's chapter and character", (sa["chapter"], sa["who"]) == (sb["chapter"], sb["who"]), (sa["chapter"], sa["who"], sb["chapter"], sb["who"]))
        need(r, "the host's story", sa["flows"] == sb["flows"], (sa["flows"], sb["flows"]))
        need(r, "the view", a["tps"] == TPS, a["tps"])
        need(r, "still no save of its own", lua("A", "return tostring(coop8_coopsave_none()) .. tostring(coop8_hostworld.nosave)") == "truetrue")
        bag = lua("A", BAG)
        want = b["money"] if way == "menu" or bag != bag0 else lei
        need(r, "Lei", a["money"] == want, (a["money"], "want", want, "host", b["money"], bag0, bag))
        st = on_update("A", STATS), on_update("B", STATS)
        w = checkpoint(r, "just landed")
        lt = max((winshot.light("A") or (0, 0)) for _ in range(3))
        need(r, "the picture is there", lt[0] > 5, lt)
        lei = 1000 + r
        lua("A", MONEY % lei)
        time.sleep(25)
        a2 = info("A")
        need(r, "still standing there", a2.get("play") and abs(a2["y"] - a["y"]) < 2, (a["y"], a2.get("y")))
        checkpoint(r, "later")
        need(r, "saves unchanged", saves() == before)
        done_rounds += 1
        print(f"   ok {time.time() - t:.0f} s, Lei {a['money']}, unlocks A {st[0]} B {st[1]}, gate [{w}], light {lt[0]:.0f}, {mem()}, {len(bad)} bad", flush=True)
    if "on" in ARGS and not {"A", "B"} - set(sp.copy_pids()):
        play_on()
finally:
    give_back()
print("bad:", *bad, sep="\n  ")
check(f"{N} rounds, {(time.time() - t00) / 60:.0f} min", done_rounds == N and not bad, f"{done_rounds} whole, {len(bad)} bad")
check("no script errors", errors() == err0, (err0, errors()))
check("saves unchanged", saves() == before)
sys.exit(done("TNSOAK"))
