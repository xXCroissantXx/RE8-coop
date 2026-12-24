#!/bin/bash
# house_look.sh <folder> <wait> [far] (dev probe): fresh games to the first house's door, then t_house_look.py
cd "$(dirname "$0")"; mkdir -p "$1"
bash fresh.sh | tail -1; python -I -u main_pair.py Chapter2_1 2>&1 | tail -1
QUICK=1 timeout 540 python -I -u -X utf8 route_walk.py 12 --stop-at c02_1_BarnMain=110 > "$1/walk.txt" 2>&1; grep -c "STOP-AT" "$1/walk.txt"
timeout 300 python -I -X utf8 t_house_look.py "$@"
