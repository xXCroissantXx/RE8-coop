"""split_on.py (dev): fresh_split.sh's two games played as split screen without the helper: A switched on as the lobby does it (the plugin's own
session, half the picture's settings, the controllers), B runs already.    python -I -X utf8 split_on.py on [keyboard,pad] | off"""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import v8bots  # noqa: E402


def lua(c, code): return v8bots.lua(c, code)[1]


def on(one, two, light=False):
    # (the helper's part is said to be done: "running" for whatever is asked)
    lua("A", """local W = coop8_split.lobby coop8_split_helper_read = function() return { id = W.st and W.st.id or 0, phase = 'running', msg = '', monitors = 1, room = 30, time = os.time() } end
        coop8_split_add({ inputs = { '%s', '%s' }, screen = 'stacked', fps = 60, light = %s }) return 1""" % (one, two, str(light).lower()))
    t = time.time()
    while time.time() - t < 20 and lua("A", "local s = coop8_session() return coop8_split_phase() .. s.type .. #s.members_list") != "onlocal2": time.sleep(0.3)
    return lua("A", "local s = coop8_session() return coop8_split_phase() .. ' ' .. s.type .. ' ' .. #s.members_list")


def off(): return lua("A", "coop8_split_remove() return 1")


if __name__ == "__main__":
    print(on(*(sys.argv[2] if len(sys.argv) > 2 else "keyboard,pad").split(",")) if sys.argv[1] == "on" else off())
