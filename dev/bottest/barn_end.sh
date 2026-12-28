#!/bin/bash
# barn_end.sh <folder> (dev probe): fresh games to the end of the lycan siege, then t_barn_end.py
cd "$(dirname "$0")"; mkdir -p "$1"
bash fresh.sh | tail -1; python -I -u main_pair.py Chapter2_1 2>&1 | tail -1
QUICK=1 timeout 700 python -I -u -X utf8 route_walk.py 24 --stop-at c02_1_BarnMain=500 > "$1/walk.txt" 2>&1; grep "STOP-AT\|^== " "$1/walk.txt" | tail -3 | cut -c1-200
timeout 260 python -I -X utf8 -u t_barn_end.py "$1"
