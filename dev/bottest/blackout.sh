#!/bin/bash
# blackout.sh <start step> <secs> (dev only): Rose's House Beneviento from that step on by itself: step, black fade and the doll puzzle's places in both games, a line at each change
cd "$(dirname "$0")"; O=results/play/blackout.txt
{ bash fresh.sh | tail -1; timeout 400 python -I -X utf8 ch10_pair.py Chapter10_2_2 | tail -1; timeout 240 python -I -u -X utf8 ff.py c10_2_2_Main ${1:-220} | tail -1
timeout $(( ${2:-40} + 15 )) python -I -u -X utf8 step_watch.py ${2:-40} push
} > $O 2>&1; echo BLACKOUT-DONE
