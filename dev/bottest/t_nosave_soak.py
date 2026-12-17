"""t_nosave_soak.py (dev test, two bots in play, linked; NOTHING IS WRITTEN: the save guard is on): a guest (A) with no save at all
for an hour or so. The host (B) goes from chapter to chapter; the guest follows, in turn, by joining from the main menu, by dying and
Restart, and from the F9 menu. In every chapter: checkpoints (none may be written), the guest's own Lei, its view, no host statistics.
    python -I t_nosave_soak.py [rounds, 18] [tps] [on]      (in the background, to a file: about 3 min a round)
on: then both play on from Chapter 1 into Chapter 2_1 (the story pushed on with the game's own "next", ff.py), up to 25 min.
A's game is made to find no saves (snip/ns_hide.lua: what it reads back, not the disk)."""
import os, re, sys, threading, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hwlib import *  # noqa: F401,F403
import ch_start, ff, load_slot, winshot
from t_hostworld_menu_lib import FAKE, to_menu

ARGS = sys.argv[1:]
N = int(next((a for a in ARGS if a.isdigit()), "18"))
TPS = "tps" in ARGS
LOGS = {"A": "C:/RE8-coop-test2/re2_framework_log.txt", "B": "C:/RE8-coop-test/re2_framework_log.txt"}
KIT = "coop8_kit.txt", "coop8_kit_slot4.txt", "coop8_coopsaves.txt", "coop8_coopsave_now.txt", "coop8_coopsave_pending.txt"
CHS = ["slot3", "Chapter2_3", "Chapter3_1", "slot4", "Chapter2_5", "Chapter1", "Chapter2_6", "Chapter3_2", "Chapter2_4", "Chapter2_7"]
WAYS = ["menu", "restart", "f9"]
ROOM = {"Chapter2_2", "Chapter2_3", "Chapter2_4", "Chapter2_5", "Chapter2_6", "Chapter2_7"}
BAG = "return tostring(sdk.get_managed_singleton('app.InventoryManager'):call('getActiveInventoryName'):get_field('V'))"
MONEY = INV + "INV(sdk.get_managed_singleton('app.InventoryManager')):call('setMoney', %d) return 1"
STATS = """local secs, list = coop8_hostworld_snapshot() local r = 'none'
for _, s in ipairs(secs) do if s:get_type_definition():get_full_name() == 'app.GameRecordManager.SaveData' then r = tostring(s:get_field('UnlockWorks'):call('get_Count')) end end
list:call('Clear') return r"""
bad = []


def need(r, what, ok, detail=""):
    if not ok:
        bad.append(f"round {r}: {what} {detail}")
        print("   BAD", what, detail, flush=True)
    return ok


def errors():
    return {c: sum("[coop8_" in l and "error" in l.lower() for l in open(p, encoding="utf-8", errors="replace")) for c, p in LOGS.items()}


def mem():
    out, pids = [], sp.copy_pids()
    for c in "AB":
        r = os.popen(f'tasklist /fi "PID eq {pids.get(c)}" /fo csv /nh').read().strip().split('","')[-1]
        out.append(f"{c} {int(''.join(x for x in r if x.isdigit()) or 0) // 1024} MB lua " + lua(c, "return math.floor(collectgarbage('count') / 1024)"))
    return ", ".join(out)


def host_to(ch):
    lua("B", "coop8_join_force(nil) return 1")
    if ch.startswith("slot"):
        load_slot.main("B", ch[4:])
    else:
        if not ch_start.start("B", ch):
            return False
        ch_start.past_scenes("B")
        if ch in ROOM:
            lua("B", open(os.path.join(HERE, "story_lib.lua"), encoding="utf-8").read())
            f = re.search(r"(c0\d_\d_Main)=0", ch_start.state("B").get("flows", ""))
            if f:
                lua("B", f'return SR.send_next("{f.group(1)}")'); time.sleep(4); ch_start.past_scenes("B", 60)
            print("   host at", ch_start.to_a_room("B"), flush=True)
    lua("B", "BOT_WALK = BOT_WALK or {} BOT_WALK.follow2, BOT_WALK.on = false, false coop8_join_force('host') coop8_join_state.role = 'host' return 1")
    time.sleep(6)
    return True


def follow(way, r):
    s = info("A")["swaps"]
    if way == "menu":
        need(r, "to the main menu", to_menu("A"))
        lua("A", FAKE % "none"); time.sleep(2)
        s = info("A")["swaps"]
        lua("A", "coop8_join_world = 'host' sdk.get_managed_singleton('app.GameRecordManager'):call('setTPSMode', %s) "
                 "coop8_lobby_note_join('109775241000000001', 'Chapter 2-1') return 1" % ("true" if TPS else "false"))
        lua("A", FAKE % "joined")
    elif way == "restart":
        t = info("A")["text_t"]
        lua("A", "BOT_GOD_ON, coop8_revive_off = false, false return 1"); time.sleep(2)
        lua("A", "sdk.get_managed_singleton('app.GameOverManager'):call('requestGameOver') return 1")
        need(r, "a newer copy while down", until("A", f"return tostring((coop8_hostworld.text_t or 0) > {t or 0!r})", 40), lua("A", "return tostring(NJ_SAID)")[-120:])
        time.sleep(1)
        lua("A", "coop8_send_event('gameover') coop8_revive.downed = false coop8_revive.allow_death, coop8_revive.allow_t = true, os.clock() "
                 "sdk.get_managed_singleton('app.GameOverManager'):call('requestGameOver') return 1")
        need(r, "the game over screen", until("A", "return tostring(B.game_over())", 40)); time.sleep(3)
        s = info("A")["swaps"]
        lua("A", "return B.retry()")
    else:
        asked = lua("A", "return tostring(coop8_hostworld_load_now('Bot B'))")
        need(r, "F9 can ask", asked == "true", asked)
    return s


def checkpoint(r, where):
    lua("A", "CSK.w = {} local m = sdk.get_managed_singleton('app.SaveLoadFlowManager') return tostring(pcall(m.call, m, 'requestAutoSave'))")
    time.sleep(4)
    w = lua("A", "return table.concat(CSK.w, ',')")
    need(r, "a checkpoint isn't written, " + where, "true" not in w, w)
    return w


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
lua("A", "NJ = {} for _, f in ipairs({ '%s' }) do NJ[f] = fs.read(f) or '' end NJ_SAY = coop8_join_say NJ_SAID = '' "
         "coop8_join_say = function(t, ...) NJ_SAID = NJ_SAID .. ' / ' .. t return NJ_SAY(t, ...) end CSK = { w = {} } CSK_GATE = coop8_coopsave_may_write "
         "coop8_coopsave_may_write = function(slot) local ok = CSK_GATE(slot) CSK.w[#CSK.w + 1] = tostring(slot) .. ' ' .. tostring(ok) return ok end return 1" % "', '".join(KIT))
t00, done_rounds = time.time(), 0
try:
    lua("A", snip("ns_hide.lua"))
    lua("A", "NS_HIDE, NS_SHOW = true, nil return 1")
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
    lua("A", "NS_HIDE, NS_SHOW = false, nil coop8_coopsave_may_write = CSK_GATE coop8_join_force(nil) coop8_session_fake = nil coop8_join_say = NJ_SAY "
             "for f, t in pairs(NJ) do fs.write(f, t) end coop8_coopsave.list = coop8_coopsave_parse(fs.read('coop8_coopsaves.txt')) "
             "coop8_kit.rec, coop8_kit.src, coop8_kit.player, coop8_kit.wanted = nil, nil, nil, false return 1")
    lua("B", "coop8_join_force(nil) return 1")
print("bad:", *bad, sep="\n  ")
check(f"{N} rounds, {(time.time() - t00) / 60:.0f} min", done_rounds == N and not bad, f"{done_rounds} whole, {len(bad)} bad")
check("no script errors", errors() == err0, (err0, errors()))
check("saves unchanged", saves() == before)
sys.exit(done("TNSOAK"))
