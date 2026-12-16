"""t_hostworld_chapters.py (dev test, two bots, linked): the guest (A, its own save slot 3, Chapter 2_1) loads the host's (B)
world in every chapter the host can be started in (ch_start.py), and goes home again.
    python -I tps_continue.py A 3     first, for [tps]: a slot load only keeps third person
    python -I t_hostworld_chapters.py [tps] [Chapter2_3 ...]     (all of them without a name; slot4 = the castle save)"""
import os, re, struct, sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
from ch_start import *  # noqa: F401,F403
import load_slot, winshot

TPS = "tps" in sys.argv[1:]
ALL = ["Chapter1", "slot4", "Chapter2_3", "Chapter2_4", "Chapter2_5", "Chapter2_6", "Chapter2_7", "Chapter3_1", "Chapter3_2"]
CHS = [a for a in sys.argv[1:] if a != "tps"] or ALL
HOME = {"Chapter2_2", "Chapter2_3", "Chapter2_4", "Chapter2_5", "Chapter2_6", "Chapter2_7"}      # (these start away from their rooms)
BAG = "return tostring(sdk.get_managed_singleton('app.InventoryManager'):call('getActiveInventoryName'):get_field('V'))"
OWN = ("InventoryManager", "ItemBoxManager", "GameRecordManager", "TutorialManager", "FileManager", "RecipeManager", "SaveDataSection_SaveLoad", "PlayerInfo")
MONEY = "INV(sdk.get_managed_singleton('app.InventoryManager'))"


def world(c):
    if not on_update(c, snip("ch_world.lua")).isdigit():
        return {}
    out = {}
    for l in open(os.path.join(v8bots.COPIES[c], "reframework", "data", "coop8_chworld.txt"), encoding="utf-8").read().split("\n"):
        t, g, h, v = l.split(" ", 3)
        out[(t, g)] = (h, v)
    return out


def own(c):
    """our own things, without what every load changes by itself: the play time (ms) an item was last in hand, and the empty
    money entries the game adds to the item boxes' record at each save (4 each time, in an unmodded game too)"""
    out = []
    for l in on_update(c, snip("ch_own.lua")).split("\n"):
        v = l.split("|")
        cut = next((i for i, x in enumerate(v) if "ItemBoxManager.SaveData.MoneyUnit>" in x), len(v))
        out.append([x for x in v[:cut] if not (len(x) == 16 and re.fullmatch("[0-9a-f]+", x) and 1e5 < struct.unpack("<d", bytes.fromhex(x))[0] < 1e9)])
    return out


def light(c):
    best = (0, 0.0)
    for _ in range(6):
        best = max(best, winshot.light(c) or best)
        if best[0] > 40:
            break
        time.sleep(1)
    return best


before = saves()
for ch in CHS:
    print(f"== {ch}", flush=True)
    if {"A", "B"} - set(sp.copy_pids()):
        check(ch + ": both games run", False); break
    first = len(ROWS)
    if ch == "slot4":
        load_slot.main("B", "4")
    elif not start("B", ch):
        check(ch + ": the host starts there", False); continue
    past_scenes("B")
    if ch in HOME:
        lua("B", open(join(HERE, "story_lib.lua"), encoding="utf-8").read())
        f = re.search(r"(c0\d_\d_Main)=0", state("B").get("flows", ""))
        if f:
            lua("B", f'return SR.send_next("{f.group(1)}")'); time.sleep(4); past_scenes("B", 60)
        print("host at", to_a_room("B"))
    load_slot.main("A", "3", "tps" if TPS else "fps")
    for c in "AB":
        lua(c, "BOT_WALK = BOT_WALK or {} BOT_WALK.follow2, BOT_WALK.on = false, false return 1")
    lua("A", INV + MONEY + ":call('setMoney', 4321) return 1")
    time.sleep(8)
    own0 = own("A")
    lua("B", "coop8_join_state.role = 'host' return 1")
    lua("A", "coop8_join_state.role, coop8_join_state.phase = 'guest', nil return 1")
    hb = world("B")
    a0, b0, bags = info("A"), state("B"), (lua("A", BAG), lua("B", BAG))
    print("host:", {k: b0.get(k) for k in ("chapter", "who", "x", "y", "z", "flows")})
    t = time.time()
    if lua("A", "return tostring(coop8_hostworld_load_now('Bot B'))") != "true":
        check(ch + ": the guest can ask", False, (lua("A", "return tostring(coop8_join_role()) .. ' ' .. tostring(coop8_friend_pos(os.clock()) ~= nil)"), a0)); continue
    while time.time() - t < 90 and info("A").get("waiting"):
        time.sleep(0.2)
    print(f"  the world came in {time.time() - t:.1f} s:", lua("A", "return (fs.read('coopnet_world_state.txt') or ''):gsub('%s+', ' ')"), "|", info("A")["msg"])
    ok = into_play("A", swaps=a0["swaps"] + 1)
    a1, b1, sa = info("A"), state("B"), state("A")
    ga = world("A") if ok else {}
    if "A" not in sp.copy_pids():
        check(ch + ": the guest's game still runs", False); break
    print(f"  in play after {time.time() - t:.0f} s:", {k: sa.get(k) for k in ("chapter", "who", "x", "y", "z", "flows")})
    if not check(ch + ": in the host's world", ok and a1.get("borrowed") and a1["swaps"] == a0["swaps"] + 1, a1.get("msg")):
        continue
    check("  the host's chapter", sa["chapter"] == b1["chapter"], (sa["chapter"], b1["chapter"]))
    check("  the same character", sa["who"] == b1["who"], (sa["who"], b1["who"]))
    check("  the view it had", a0["tps"] == a1["tps"] == TPS, (a0["tps"], a1["tps"]))
    d = ((a1["x"] - b1["x"]) ** 2 + (a1["y"] - b1["y"]) ** 2 + (a1["z"] - b1["z"]) ** 2) ** .5
    check("  at the host's place", d < 6, f"{d:.1f} m")
    check("  the host's story", sa["flows"] == b1["flows"], "" if sa["flows"] == b1["flows"] else (sa["flows"], b1["flows"]))
    miss = [k for k in hb if k not in ga and not k[0].startswith(OWN)]
    diff = [k for k in hb if k in ga and ga[k][0] != hb[k][0] and not k[0].startswith(OWN)]
    print(f"  records: host {len(hb)}, guest {len(ga)}, missing {len(miss)}, different {len(diff)}")
    kinds = {}
    for k in miss: kinds["missing " + k[0]] = kinds.get("missing " + k[0], 0) + 1
    for k in diff: kinds["differs " + k[0]] = kinds.get("differs " + k[0], 0) + 1
    for k, n in sorted(kinds.items(), key=lambda x: -x[1])[:12]:
        print(f"    {n} {k}")
    for k in diff[:6]:
        x, y = hb[k][1].split("|"), ga[k][1].split("|")
        print("    ", k[0], k[1][:8], [(i, p[:40], q[:40]) for i, (p, q) in enumerate(zip(x, y)) if p != q][:4])
    check("  no record of the host's missing", not miss, len(miss))
    lt = light("A")
    winshot.main(["", "A", f"results/gw_{ch}_A.png"]); winshot.main(["", "B", f"results/gw_{ch}_B.png"])
    check("  the picture is there", lt[0] > 20, lt)
    check("  joined again", until("A", "return tostring(coop8_join_role())", 90, "guest"), info("A").get("phase"))
    time.sleep(30)
    s1 = state("A")
    print("  world check:", lua("A", "local s = coop8_check_status(os.clock()) return 'differs ' .. tostring(s.differs) .. ', fixed ' .. tostring(s.fixed)"))
    check("  still standing there 30 s later", s1.get("play") and abs(s1["y"] - a1["y"]) < 2, (round(a1["y"], 1), round(s1.get("y") or 999, 1)))
    hosts = info("B")["money"]                  # (Chapter 1's Ethan and Chris have bags of their own: the host's then)
    check("  whose Lei: " + ("ours" if bags[0] == bags[1] else "the host's"), a1["money"] == (4321 if bags[0] == bags[1] else hosts), (a1["money"], hosts, bags))
    # home
    load_slot.main("A", "3", "tps" if TPS else "fps")
    a2 = info("A")
    check("  home: our own save", a2["play"] and not a2["borrowed"] and a2["chapter"] == "Chapter2_1", a2)
    check("  home: our own Lei", until("A", INV + f"return tostring({MONEY}:call('getMoney') == 4321)", 20), info("A")["money"])
    time.sleep(8)
    own1 = own("A")
    same = own0 == own1
    check("  home: our own things as before", same, "" if same else [(p[:60], q[:60]) for a, b in zip(own0, own1) for p, q in zip(a, b) if p != q][:6])
    check("  saves unchanged", saves() == before)
    print(f"-- {ch} {sum(ROWS[first:])}/{len(ROWS) - first}", flush=True)
sys.exit(done("THWC"))
