"""t_chapter_story.py (dev test, two bots in play, linked; NOTHING IS WRITTEN: the save guard is on): the game's own chapter changes
in play, to the end of the story. The host (B) starts in a chapter and its story is pushed on with the game's own "next"; the guest (A),
with no save of its own, follows. At every change: still the host's world, the same chapter, step and character, its own Lei
(Chris has the host's), no checkpoint written; then it dies there and presses Restart. After the credits: the game's save screen.
    python -I t_chapter_story.py [Chapter2_7] [norestart] [tps]        (in the background, to a file: about 15 min)
The changes (read in the game's code, 2026-12-16: RequestChapterJumpAction, InGameChapterJumpTrg):
    requestNewGameJump(next, false)      1 -> 2_1, 2_7 -> 3_1 (Chris), 3_1 -> 3_122, 3_122 -> 3_2 (Ethan)
    requestChangeChapter_InGame(next)    2_1 -> 2_2, 2_2 / 2_3 / 2_4 / 2_8 -> 2_6, 2_6 -> 2_3 / 2_4 / 2_5 / 2_8, 2_5 -> 2_7: asked by a
                                         doorway the player walks through (snip/cc_trg.lua), once the main flow is at its last step
    requestEndCreditsJump()              3_2 -> the credits, then EndingSaveFlow: the finished game's save screen"""
import os, re, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from soak_lib import *  # noqa: F401,F403
import winshot

ARGS = sys.argv[1:]
FROM = next((a for a in ARGS if a.startswith(("Chapter", "slot"))), "Chapter2_7")
CALLS = "return table.concat(CCT.log, ', ')"
ENDING = """local t = {}
for _, n in ipairs({ 'app.EndCreditsFlow', 'app.EndingSaveFlow' }) do
    local a = sdk.call_native_func(sdk.get_native_singleton('via.SceneManager'), sdk.find_type_definition('via.SceneManager'), 'get_CurrentScene'):call('findComponents(System.Type)', sdk.typeof(n))
    local c = a and coop8_elements(a)[1]
    t[#t + 1] = n:match('(%w+)$') .. '=' .. (c and tostring(c:get_field('Rno') or c:get_field('<Rno>k__BackingField') or 'there') or 'none')
end
return table.concat(t, ' ')"""


def st(c):
    s = ch_start.state(c)
    f = re.findall(r"(c0\d_\w+?_Main)=(\d+)", s.get("flows", ""))
    s["at"] = f[0] if f else None
    s["where"] = f[0][0][:-5] if f else None          # (the loaded story: coop8_current_chapter has no name for c03_122)
    return s


def both(secs, what):
    """both in play in the same part of the story -> their states"""
    end = time.time() + secs
    while time.time() < end:
        a, b = st("A"), st("B")
        if a.get("play") and b.get("play") and a["where"] and a["at"] == b["at"]:
            return a, b
        if len(sp.copy_pids()) < 2:
            return None
        for c in "AB":
            lua(c, "return tostring(coop8_skip_scene('bot'))")
        time.sleep(2)
    print("   not together:", what, a, b, flush=True)
    return None


def doorway(c="B"):
    """a player (the host) through the loaded doorways that ask for the next chapter -> which one did, or None"""
    asked = lua(c, CALLS)
    for l in lua(c, snip("cc_trg.lua")).split("\n"):
        g = re.match(r"(\S+) at (\S+) (\S+) (\S+) in", l)
        if not g:
            continue
        x, y, z = (float(v) for v in g.groups()[1:])
        print("      doorway", l, flush=True)
        for dx, dz, dy in ((0, 0, .3), (0, 0, 1.2), (0, 0, -1.2), (1, 0, .3), (-1, 0, .3), (0, 1, .3), (0, -1, .3)):   # (4 m beside 2_1's is a drop)
            lua(c, f"return B.warp({x + dx}, {y + dy}, {z + dz})"); time.sleep(2.5)
            if lua(c, CALLS) != asked:
                return g.group(1)
        print("      it asked nothing:", {k: info(c).get(k) for k in ("down", "x", "y", "z", "msg")}, flush=True)
    return None


def push(secs, until_where):
    """the host's main flow on to its next node, again and again, till the story is somewhere else (or the credits roll)"""
    end, last, seen, seen_t, doors = time.time() + secs, 0, None, time.time(), 0
    while time.time() < end:
        if len(sp.copy_pids()) < 2:
            return "a game is gone"
        for c in "AB":
            lua(c, "return tostring(coop8_skip_scene('bot'))")
        if "EndCredits" in lua("B", CALLS):
            return "credits"
        b = st("B")
        if b["where"] and b["where"] != until_where and b.get("play"):
            return b["where"]
        if b["at"] and b["at"] != seen:              # (the steps read empty for a frame now and then)
            seen, seen_t = b["at"], time.time(); print("     ", *seen, flush=True)
        if b["at"] and b.get("play") and not b.get("event"):
            same = st("A")["at"] == b["at"]
            at_end = time.time() - last > 4 and (time.time() - seen_t > 45 or lua("B", f"return SR.next_node('{b['at'][0]}')").endswith(" nil"))
            if at_end and doors < 4:
                doors += 1
                print("      last step: the doorway", doorway(), lua("B", CALLS), flush=True)
                time.sleep(4); seen_t = time.time()
            elif at_end:
                return "stuck at " + str(seen)
            elif time.time() - last > (6 if same else 30):
                lua("B", f"return SR.send_next('{b['at'][0]}')"); last = time.time()
        time.sleep(2)
    return "stuck at " + str(seen)


before, err0 = saves(), errors()
watch()
changes, t00 = [], time.time()
try:
    need("start", "the host starts there", host_to(FROM, room=False))
    s = follow("menu", "start")
    if not need("start", "in the host's world", into_play("A", 150, swaps=s + 1) and info("A")["borrowed"], info("A")):
        raise SystemExit(1)
    time.sleep(8)
    for c in "AB":
        lua(c, open(os.path.join(HERE, "story_lib.lua"), encoding="utf-8").read()); lua(c, snip("cc_trace.lua")); lua(c, "return B.god_on()")
    lua("A", "BOT_WALK.follow2 = true BOT_GOD_ON, coop8_revive_off = true, false CSK.w = {} return 1")
    lua("A", MONEY % 4242); lua("B", MONEY % 1111)
    ethan, where = 4242, st("B")["where"]
    while len(changes) < 12:
        print(f"== {time.time() - t00:.0f} s, from {where}", flush=True)
        to = push(400, where)
        if to.startswith(("stuck", "a game")):
            need(where, "the story goes on", False, to); break
        if to == "credits":
            changes.append(where + " -> credits"); break
        r = f"{where} -> {to}"
        changes.append(r)
        if "InGame" in lua("B", CALLS).split(", ")[-1] and st("A")["where"] == where:
            # (a doorway in the village: nobody is taken along, the guest walks through it too)
            print("      told:", lua("A", "return tostring(NJ_SAID)")[-160:], flush=True)
            print("      the guest through the doorway:", doorway("A"), lua("A", CALLS), flush=True)
        now = both(120, r)
        if not need(r, "both are there", now):
            break
        time.sleep(6)
        a, b = now; ia, ib = info("A"), info("B")
        calls = lua("A", CALLS)
        need(r, "still the host's world", ia["borrowed"], ia)
        need(r, "the same character", a["who"] == b["who"], (a["who"], b["who"]))
        chris = a["who"] != "pl1000"
        want = ib["money"] if chris else ethan
        need(r, "Lei", ia["money"] == want, (ia["money"], "want", want, "host", ib["money"]))
        w = checkpoint(r, "after the change")
        need(r, "no checkpoint written", "true" not in lua("A", "return table.concat(CSK.w, ',')"))
        need(r, "saves unchanged", saves() == before)
        print(f"   {r}: {a['who']}, Lei {ia['money']} / {ib['money']}, asked here [{calls}]", flush=True)
        if "norestart" not in ARGS and to != "c03_122":          # (a short scene at the house: nothing there can kill)
            lua("A", "BOT_WALK.follow2 = false return 1")
            s = follow("restart", r)
            ok = into_play("A", 150, swaps=s + 1); time.sleep(6)
            a, b, ia = st("A"), st("B"), info("A")
            need(r, "Restart: in the host's world", ok and ia.get("borrowed") and ia["swaps"] == s + 1, (ia, lua("A", "return tostring(NJ_SAID)")[-160:]))
            need(r, "  at the host's step", a["at"] == b["at"], (a["at"], b["at"]))
            need(r, "  the same character", a["who"] == b["who"], (a["who"], b["who"]))
            need(r, "  Lei", ia.get("money") == want, (ia.get("money"), "want", want))
            print(f"   Restart there: {a['at']}, {a['who']}, Lei {ia.get('money')}", flush=True)
            lua("A", snip("cc_trace.lua")); lua("A", "BOT_WALK.follow2 = true BOT_GOD_ON, coop8_revive_off = true, false return B.god_on()")
        where = to
    if changes and changes[-1].endswith("credits") and len(sp.copy_pids()) == 2:
        print("== the credits", flush=True)
        seen, t = None, time.time()
        while time.time() - t < 1500:
            now = [lua(c, ENDING) + " drawn " + " ".join(sp.gui_list(c).split())[:160] for c in "AB"]
            if now != seen:
                print(f"   {time.time() - t:5.0f} s A {now[0]}\n           B {now[1]}", flush=True); seen = now
            if all("DialogApp" in n or "GUIDialog" in n or "GUISaveLoad" in n or "GUIEndCreditEnd" in n for n in now):     # (the last screen waits for a key)
                break
            time.sleep(5)
        ia = info("A")
        need("ending", "still the host's world", ia.get("borrowed"), ia)
        empty = lua("A", "for n = 20, 1, -1 do local s = coop8_coopsave_stamps() if s and s[n] == nil then return tostring(n) end end return 'none'")
        need("ending", "the finished game can be saved in an empty slot", empty != "none" and lua("A", f"return tostring(coop8_coopsave_refused({empty}))") == "false",
             (empty, lua("A", "return tostring(NJ_SAID)")[-120:]))
        need("ending", "no save written", "true" not in lua("A", "return table.concat(CSK.w, ',')"))
        for c in "AB":
            winshot.main(["", c, f"results/cc_end_{c}.png"])
finally:
    if len(sp.copy_pids()) == 2:
        give_back()
print("changes:", *changes, sep="\n  ")
print("bad:", *bad, sep="\n  ")
check(f"{len(changes)} chapter changes, {(time.time() - t00) / 60:.0f} min", changes and not bad, f"{len(bad)} bad")
check("no script errors", errors() == err0, (err0, errors()))
check("saves unchanged", saves() == before)
sys.exit(done("TCHSTORY"))
