"""hwlib.py (dev only): shared by the t_hostworld_*.py tests (the guest, bot A, loads the host's, bot B's, world)."""
import json, os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import start_pair as sp, v8bots  # noqa: E402
ROWS = []


def lua(c, code, t=30):
    return str(v8bots.lua(c, code, t)[1]).strip()


def snip(n):
    return open(os.path.join(HERE, "snip", n), encoding="utf-8").read()


def on_update(c, code, t=30):
    """code (it returns a text) run once in the game's own update. What reads the managers' records (coop8_hostworld_snapshot)
    must run there: from a request, so while drawing, it crashed the game in InventoryManager.doUpdate (2026-12-15)"""
    lua(c, "ON_UP = { f = function() " + code + """ end }
if not ON_UP_HOOKED then ON_UP_HOOKED = true
    re.on_application_entry("UpdateBehavior", function()
        local u = ON_UP
        if u and u.f then local f = u.f u.f = nil local ok, r = pcall(f) u.r = (ok and "" or "ERROR ") .. tostring(r) end
    end)
end return 1""")
    end = time.time() + t
    while time.time() < end:
        r = lua(c, "return ON_UP.r and ('R' .. ON_UP.r) or 'wait'")
        if r[:1] == "R":
            return r[1:]
        time.sleep(0.2)
    return "ERROR no update"


def check(name, ok, detail=""):
    ROWS.append(bool(ok))
    print(("PASS " if ok else "FAIL ") + name + (": " + str(detail) if detail != "" else ""), flush=True)
    return bool(ok)


def until(c, code, secs, want="true", every=1.0):
    end, r = time.time() + secs, ""
    while time.time() < end:
        r = lua(c, code)
        if r == want:
            return True
        time.sleep(every)
    return False


INV = "local function INV(im) return im and im:call('get_activeInventory') end "
INFO = INV + """local p = sdk.get_managed_singleton('app.PropsManager'):get_field('<Player>k__BackingField')
local t = p and p:call('get_Transform'):call('get_Position')
local im = sdk.get_managed_singleton('app.InventoryManager')
local inv = INV(im)
local W = coop8_hostworld
return json.dump_string({ play = coop8_in_play() == true, x = t and t.x, y = t and t.y, z = t and t.z, chapter = coop8_current_chapter(),
  money = inv and inv:call("getMoney") or -1, borrowed = W.borrowed, swaps = W.swaps, blocked = W.blocked, role = tostring(coop8_join_role()),
  phase = tostring(coop8_join_state.phase), msg = coop8_join_state.msg, text = W.text and #W.text or 0, text_t = W.text_t, down = coop8_revive.downed, waiting = W.q ~= nil,
  tps = sdk.find_type_definition('app.UtilApp'):get_method('isTPSGameMode'):call(nil) })"""


def info(c):
    r = lua(c, INFO)
    try:
        return json.loads(r)
    except ValueError:
        return {"error": r}


def into_play(c, secs=150, swaps=None):
    """answers "press F" as the player would, till in play and settled (swaps: first the host's world for the nth time)"""
    lua(c, snip("nk_confirm.lua"))
    if swaps is not None and not until(c, "return tostring(coop8_hostworld.swaps >= %d)" % swaps, 60, every=0.5):
        print("no swap in 60 s:", info(c))
        return into_play(c, secs) and False
    end = time.time() + secs
    while time.time() < end:
        if until(c, "return tostring(coop8_in_play() == true and coop8_hostworld.landing == nil and coop8_settled(os.clock()) == true)", 4):
            return True
        # (the helper gives up when no load has begun after 5 s: armed again at the next loading screen)
        if lua(c, "local s = sdk.get_managed_singleton('app.SceneTransitionManager') return tostring(s:call('get_isRunningTransition') == true "
                  "and not (bot.nk and bot.nk.phase == 'fscreen'))") == "true":
            lua(c, snip("nk_confirm.lua"))
    return False


def saves():
    return v8bots.savehash()


def done(name):
    print(f"{name} {sum(ROWS)}/{len(ROWS)}", flush=True)
    return 0 if all(ROWS) else 1
