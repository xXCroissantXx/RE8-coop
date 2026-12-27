"""film_probe.py (dev only): what both games say during the opening film of a new game started from the lobby (split screen's package games)"""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import v8bots
W = """local m = sdk.get_managed_singleton('app.MovieManagerApp') local function g(n) return tostring(select(2, pcall(m.call, m, n))) end
return 'film ' .. (m and g('get_IsPlayingFullScreenMovie') or '-') .. ' play ' .. tostring(coop8_in_play()) .. ' event ' .. tostring(coop8_event_running(os.clock())) .. ' cut ' .. tostring(coop8_cutscene_running(os.clock())) .. ' scr ' .. tostring(coop8_split.scr) .. ' show ' .. tostring(coop8_split_show())"""
t, last = time.time(), {}
while time.time() - t < float(sys.argv[1]):
    for c in "AB":
        try: r = v8bots.lua(c, W)[1]
        except Exception as e: r = type(e).__name__
        if r != last.get(c): last[c] = r; print(f"{time.time() - t:6.1f} {c} {r}", flush=True)
    time.sleep(0.5)
