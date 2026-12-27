"""t_split_pads.py (dev): A and B in play as split-screen players 1 and 2 (COOP8_SPLIT), two stand-in controllers in each game: each game
obeys its own player's only, in play and in the menus, in the background; a controller that drops out is claimed again."""
import os, re, sys, time
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import split_on, start_pair as sp, v8bots  # noqa: E402
bad = []


def L(c, code):
    ok, r = v8bots.lua(c, code)
    if not ok:
        print("lua", c, r)
    return str(r)


def ok(what, good, more=""):
    print("PASS" if good else "FAIL", what, more, flush=True)
    good or bad.append(what)


def cfg(inputs):
    os.environ["COOP8_SPLIT"] = inputs
    sp.split_files("B", v8bots.data_dir("B")); split_on.on(*inputs.split(",")); L("A", "return tostring(coop8_split_begin(coop8_split.lobby.cfg))")      # (the lobby changes them only with player 2 off; here at once)


def hold(i, t="{}"):                                       # both games see every controller, as real ones
    for c in "AB":
        L(c, f"SD.hold[{i}] = {t} return 1")


def press(i, b, t=0.25):
    hold(i, f"{{ b = {b} }}"); time.sleep(t); hold(i); time.sleep(0.3)


def link():                                                # (what the lobby's member data does: player 1's word to player 2's game)
    L("A", "coop8_split.test_other = function() return true, SD.b end return 1")
    L("B", "coop8_split.test_other = function() return true, SD.a end return 1")


def tell():
    a = L("A", "return coop8_split_pad_word((coop8_split.pads or { has = {} }).has)")
    b = L("B", "return coop8_split_pad_word((coop8_split.pads or { has = {} }).has)")
    L("B", f"SD.a = coop8_split_pad_take('{a}') return 1"); L("A", f"SD.b = coop8_split_pad_take('{b}') return 1"); time.sleep(0.4)


def state(c):
    return L(c, "local s = coop8_split return tostring(s.pad) .. ' ' .. tostring(s.pads and s.pads.has[1]) .. ' ' .. tostring(s.pads and s.pads.has[2])")


def pos(c):
    return [float(v) for v in L(c, "local p = B.player():call('get_Transform'):call('get_Position') return string.format('%.3f %.3f', p.x, p.z)").split()]


def moved(i):                                              # both players' way while controller i pushes its stick forward, then back (a wall is near)
    best = {"A": 0.0, "B": 0.0}
    for y in (1.0, -1.0):
        a = {c: pos(c) for c in "AB"}
        hold(i, f"{{ y = {y} }}"); time.sleep(0.8); hold(i); time.sleep(0.2)
        b = {c: pos(c) for c in "AB"}
        best = {c: max(best[c], ((a[c][0] - b[c][0]) ** 2 + (a[c][1] - b[c][1]) ** 2) ** 0.5) for c in "AB"}
    return best


for c in "AB":
    L(c, "coop8_split.pads, coop8_split.pad_at, coop8_split.other_has = nil, nil, nil if SD then SD.hold, SD.out, SD.a, SD.b = {}, {}, nil, nil end return 1")
    L(c, open(os.path.join(HERE, "snip", "split_dev.lua"), encoding="utf-8").read())
    for f in ("bot_prelude.lua", os.path.join("snip", "keep_unpaused.lua")): L(c, open(os.path.join(HERE, f), encoding="utf-8").read())
# fresh, with the keyboard and one controller (the launcher's own choice)
for c in "AB": L(c, "coop8_press_collide = false return 1")       # (side by side: a friend walking into us moves us, as it should)
cfg("keyboard,pad"); link(); time.sleep(1.5); tell()
ok("keyboard and controller: player 2 is asked", state("A").startswith("none") and state("B").startswith("ask"), state("A") + " | " + state("B"))
press(16, 32); tell(); tell()
ok("and gets it", state("A") == "none nil 16" and state("B") == "have nil 16", state("A") + " | " + state("B"))
for c in "AB": L(c, "coop8_split.pads, coop8_split.pad_at, coop8_split.other_has = nil, nil, nil SD.a, SD.b = nil, nil return 1")
cfg("pad,pad"); time.sleep(1.5); tell()
ok("both are asked", state("A").startswith("ask") and state("B").startswith("ask"), state("A") + " | " + state("B"))
press(17, 32); tell(); tell()
ok("the first press is player 1's", state("A") == "have 17 nil", state("A")); ok("player 2 still asked", state("B") == "ask 17 nil", state("B"))
press(16, 32); tell(); tell()
ok("the second is player 2's", state("A") == "have 17 16" and state("B") == "have 17 16", state("A") + " | " + state("B"))
m = moved(17); ok("controller 17 walks player 1 only", m["A"] > 0.3 and m["B"] < 0.05, str(m))
m = moved(16); ok("controller 16 walks player 2 only", m["B"] > 0.3 and m["A"] < 0.05, str(m))
for c in "AB":
    L(c, "SD.out[17] = true coop8_split.test_devices = SD.list() return 1")
time.sleep(0.5); tell(); tell()
ok("unplugged: player 1 is asked, player 2 isn't", state("A") == "ask nil 16" and state("B") == "have nil 16", state("A") + " | " + state("B"))
m = moved(16); ok("player 2 walks on", m["B"] > 0.3 and m["A"] < 0.05, str(m))
for c in "AB":
    L(c, "SD.out[17] = nil coop8_split.test_devices = SD.list() return 1")
time.sleep(0.4); press(17, 32); tell(); tell()
ok("plugged in and pressed", state("A") == "have 17 16", state("A"))
# one game on the whole screen (a menu, a scene): only its player is heard. (What decides which is stood in for; the word to the other game,
# the controllers and "back" are the real ones)
SHOW = "return tostring(coop8_split_show())"
def shows(w):
    t = time.time()
    while time.time() - t < 6 and [L(c, SHOW) for c in "AB"] != [w, w]: time.sleep(0.1)
    return [L(c, SHOW) for c in "AB"], round(time.time() - t, 1)
L("A", "SPLIT_WAS = SPLIT_WAS or coop8_split_screen coop8_split_screen = function(_, _, own) return own and 2 or 1 end return 1")
r = shows("1"); ok("player 1's game whole: both know", r[0] == ["1", "1"] and r[1] < 1.5, str(r))
m = moved(16); ok("player 2 unseen: not heard", m["A"] < 0.05 and m["B"] < 0.05, str(m)); m = moved(17); ok("player 1 is", m["A"] > 0.3 and m["B"] < 0.05, str(m))
L("A", "coop8_split_pick() return 1"); r = shows("2"); ok("player 2's game whole", r[0] == ["2", "2"], str(r))
m = moved(17); ok("player 1 unseen: not heard", m["A"] < 0.05 and m["B"] < 0.05, str(m)); m = moved(16); ok("player 2 is", m["B"] > 0.3 and m["A"] < 0.05, str(m))
press(17, 128); r = shows("1"); ok("player 1's B takes the screen back", r[0] == ["1", "1"], str(r))
L("A", "coop8_split_screen = SPLIT_WAS return 1"); r = shows("0"); ok("both play: split again", r[0] == ["0", "0"], str(r)); time.sleep(0.3)
m = moved(16); ok("and both are heard", m["B"] > 0.3 and m["A"] < 0.05, str(m))
cfg("keyboard,pad"); time.sleep(1.5); tell(); tell()
ok("a keyboard player has no controller", state("A").startswith("none") and state("B").startswith("have"), state("A") + " | " + state("B"))
m = moved(17); ok("a controller nobody has walks nobody", m["A"] < 0.05 and m["B"] < 0.05, str(m))
# (a game in the background says false by itself: the hook's own word is seen by a second one, put in front of it, that says true)
KB = """if SD.kb ~= 2 then SD.kb = 2 sdk.hook(sdk.find_type_definition('app.HIDManager'):get_method('get_isEnableKeyboardMouseInput'), nil, function(r)
    if SD.say then return SD.say(r) end return r end) end
SD.say = function() return sdk.to_ptr(coop8_split_keys() and 1 or 0) end local r = sdk.get_managed_singleton('app.HIDManager'):call('get_isEnableKeyboardMouseInput') SD.say = nil return tostring(r)"""
for c in "AB": L(c, KB)
time.sleep(0.5)                                            # (a hook put in now counts from the next frame on)
kb = [L(c, KB) for c in "AB"]
ok("the keyboard is player 1's", kb == ["true", "false"], str(kb))
print("PASS" if not bad else f"FAIL {len(bad)}", "split controllers"); sys.exit(bool(bad))
