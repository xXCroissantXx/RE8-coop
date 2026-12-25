"""sh_hub.py (dev only): both bots in the village hub (main_pair.py Chapter2_6 first): Beneviento and the reservoir marked finished, the main flow on to
a step (default 1500), each step sent in both games once.      python -I -X utf8 sh_hub.py [step]"""
import sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
from hwlib import lua
TO = int(sys.argv[1]) if len(sys.argv) > 1 else 1500
F = "local t = coop8_story_flows() return tostring(t.c02_6_Main) .. ' ' .. tostring(coop8_event_running(os.clock()))"
for c in "AB":
    print(c, lua(c, "local m = sdk.get_managed_singleton('app.LevelFlowManager') m:set_field('CompleteChapter2_3', true) m:set_field('CompleteChapter2_4', true) "
                    "return tostring(m:get_field('CompleteChapter2_3'))"))
last, end = None, time.time() + 85
while time.time() < end:
    a, b = lua("A", F).split(), lua("B", F).split()
    if (a, b) != last:
        print(f"{time.time() - end + 85:.0f}s", a, b, flush=True); last = (a, b)
    if a[0].isdigit() and int(a[0]) >= TO and a[0] == b[0]:
        break
    if a[1] == "true" or b[1] == "true":
        for c in "AB":
            lua(c, "return tostring(coop8_skip_scene('bot'))")
    elif a[0] == b[0]:
        lua("A", "sdk.get_managed_singleton('app.LevelFlowManager'):call('sendNextNode', 'c02_6_Main') return 1")
    time.sleep(1.5)
