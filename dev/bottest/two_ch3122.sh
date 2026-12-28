#!/bin/bash
# two_ch3122.sh <folder> [lead] (dev probe): fresh games to c03_1_Main 1000 (~7 min), then t_ch3122.py; both games' mod logs kept
cd "$(dirname "$0")"; O=$1; shift; mkdir -p "$O"
bash fresh.sh | tail -1; python -I -u main_pair.py Chapter3_1 2>&1 | tail -1
QUICK=1 timeout 900 python -I -u -X utf8 route_walk.py 70 --stop-at c03_1_Main=1000 > "$O/walk.txt" 2>&1; grep "STOP-AT" "$O/walk.txt"
timeout 520 python -I -X utf8 -u t_ch3122.py "$@"
grep -a "coop8" /c/RE8-coop-test2/re2_framework_log.txt > "$O/logA.txt"; grep -a "coop8" /c/RE8-coop-test/re2_framework_log.txt > "$O/logB.txt"
