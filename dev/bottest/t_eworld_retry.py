"""t_eworld_retry.py (dev test, two bots): a game's Restart (game over -> Restart: its world back at its last
checkpoint) keeps, in the friend's game, the kills made before the checkpoint, and takes back the ones it undid.
Review 2026-12-02: a Restart went out as a load ("eworld load": the game's Restart calls requestLoadGameJump 0.04 s
after GUIGameOver.onRestart, bot B), so the friend forgot every kill - and a lycan killed before the checkpoint came
out alive in the friend's game only.
B picks two of its own spawn points that A doesn't have out: C, finished in B's world, and N, neither out nor
finished. B "killed" both: they go in B's list of kills told to the friend (coop8_enemies.mine) and B sends
"ekill C", "ekill N"; A keeps both (pending_kill: not out in A). Then B's game over (GameOverManager.requestGameOver,
B's god mode off for it), the game over screen's Restart (B.retry: the game's own onRestart) and the loading screen's
Continue, answered with no keys (load_nokeys' confirm hook).
PASS: A was told "eworld retry", and once B is in play again A still keeps C (finished in B's world after the
Restart: its kill stands) and has forgotten N (not finished there: B's "eundo N").

    python -I t_eworld_retry.py
"""
import os, re, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402


def lua(c, code, t=15):
    ok, r = v8bots.lua(c, code, t)
    return (str(r) if ok else "ERR " + str(r)).strip()


PICK = r"""
local E = coop8_enemies
local done, fresh = {}, {}
for id, l in pairs(E.live or {}) do
    local ok1, fin = pcall(l.info.call, l.info, "get_isCompleted")
    local ok2, sp = pcall(l.info.call, l.info, "get_isSpawned")
    if ok1 and ok2 and not coop8_enemies_scene_actor(id) and not id:find("AnimalSet", 1, true) and not id:find("/em30%d%d")
        and not id:find("#", 1, true) and not E.tracked[id] then
        if fin == true and #done < 25 then done[#done + 1] = id end
        if fin ~= true and sp ~= true and #fresh < 25 then fresh[#fresh + 1] = id end
    end
end
return table.concat(done, " ") .. "|" .. table.concat(fresh, " ")
"""
# A: an id A doesn't have out (not tracked, and its spawn point here, if any, not out)
FREE_IN_A = r"""
local E, id = coop8_enemies, '%s'
local l = E.live and E.live[id]
local ok, sp = true, false
if l then ok, sp = pcall(l.info.call, l.info, "get_isSpawned") end
return tostring(not E.tracked[id] and ok and sp ~= true)
"""
KEPT = "local E = coop8_enemies return tostring(E.pending_kill['%s'] == true) .. ' ' .. tostring(E.pending_kill['%s'] == true)"


def pick():
    r = lua("B", PICK, 20)
    if "|" not in r:
        return None, None, r
    done, fresh = [x.split() for x in r.split("|", 1)]
    c = next((i for i in done if lua("A", FREE_IN_A % i) == "true"), None)
    n = next((i for i in fresh if lua("A", FREE_IN_A % i) == "true"), None)
    return c, n, "%d finished, %d not out in B" % (len(done), len(fresh))


def log_tail(c, since):
    path = os.path.join(v8bots.COPIES[c], "re2_framework_log.txt")
    with open(path, encoding="utf-8", errors="replace") as f:
        f.seek(since)
        return f.read()


def main():
    for c in "AB":
        here = lua(c, "return tostring(coop8_friend_pos and coop8_friend_pos(os.clock()) ~= nil) .. ' ' .. tostring(coop8_settled and coop8_settled(os.clock()))")
        if here != "true true":
            print("SKIP %s doesn't see its friend or isn't settled (%s): start both and link them first" % (c, here))
            return 2
    C, N, why = pick()
    print("C (finished in B) =", C, "| N (not out in B) =", N, "|", why)
    if not (C and N):
        print("SKIP no spawn points to use here (%s)" % why)
        return 2
    clean_a = "local E = coop8_enemies E.pending_kill['%s'], E.pending_kill['%s'] = nil, nil return 'clean'" % (C, N)
    clean_b = "local E = coop8_enemies if E.mine then E.mine['%s'], E.mine['%s'] = nil, nil end return 'clean'" % (C, N)
    a_log = os.path.getsize(os.path.join(v8bots.COPIES["A"], "re2_framework_log.txt"))
    try:
        print("A", lua("A", clean_a))
        print("B kills:", lua("B", "local E = coop8_enemies E.mine = E.mine or {} E.mine['%s'], E.mine['%s'] = true, true "
                                  "coop8_send_event('ekill %s') coop8_send_event('ekill %s') return 'sent'" % (C, N, C, N)))
        kept, end = "", time.time() + 20
        while time.time() < end:
            kept = lua("A", KEPT % (C, N))
            if kept == "true true":
                break
            time.sleep(1)
        print("A keeps (C N):", kept)
        if kept != "true true":
            print("SKIP A didn't keep B's two kills (%s): the link?" % kept)
            return 2
        print("B god off:", lua("B", "RT_GOD = BOT_GOD_ON BOT_GOD_ON = false return tostring(RT_GOD) .. ' revive_off=' .. tostring(coop8_revive_off)"))
        print("B game over:", lua("B", "sdk.get_managed_singleton('app.GameOverManager'):call('requestGameOver') return 'asked'"))
        end = time.time() + 30
        while time.time() < end and lua("B", "return tostring(B.game_over())") != "true":
            time.sleep(1)
        if lua("B", "return tostring(B.game_over())") != "true":
            print("SKIP no game over screen in B")
            return 2
        time.sleep(3)
        print("B:", lua("B", "return B.retry()"))
        t0, cont = time.time(), False
        while time.time() - t0 < 180:
            r = lua("B", "local stm = sdk.get_managed_singleton('app.SceneTransitionManager') "
                         "local tr = stm:call('get_isRunningTransition') "
                         "if tr and bot.nk_hooked then bot.nk = bot.nk or {} "
                         "if bot.nk.phase ~= 'fscreen' then bot.nk = { phase = 'fscreen', asked = {}, answered = 0 } end bot.nk.want_confirm = true end "
                         "return tostring(tr) .. ' ' .. tostring(coop8_settled and coop8_settled(os.clock()))", 10)
            if r.startswith("false") and time.time() - t0 > 10:
                cont = True
                if r == "false true":
                    break
            time.sleep(2)
        lua("B", "if bot.nk then bot.nk.phase = 'done' end return 1")
        print("B back in play after %.0f s: %s" % (time.time() - t0, cont))
        if not cont:
            print("FAIL B didn't come back from its Restart")
            return 1
        # (B's story catches up with A's first, then each of B's points gets 10 s: coop8_enemies_recheck)
        left, end = "", time.time() + 120
        while time.time() < end:
            left = lua("A", KEPT % (C, N))
            if left == "true false":
                break
            time.sleep(2)
        told = re.findall(r"the friend's world restarted \((\w+)\)", log_tail("A", a_log))
        print("A was told:", told, "| A keeps (C N):", left)
        fails = []
        if told[-1:] != ["retry"]:
            fails.append("A wasn't told of a Restart (%s)" % told)
        if not left.startswith("true"):
            fails.append("A forgot C, killed before B's checkpoint")
        if not left.endswith("false"):
            fails.append("A still keeps N, which B's Restart brought back")
        if fails:
            print("FAIL " + "; ".join(fails))
            return 1
        print("PASS B's Restart: A keeps the kill made before the checkpoint (C) and forgot the one it undid (N)")
        return 0
    finally:
        lua("A", clean_a)
        lua("B", clean_b)
        lua("B", "if RT_GOD ~= nil then BOT_GOD_ON = RT_GOD end return tostring(BOT_GOD_ON)")


if __name__ == "__main__":
    sys.exit(main())
