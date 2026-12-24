#!/bin/bash
# truck.sh (dev only): fresh games, the village walked to the truck of the burning barn, t_truck.py, then on towards the castle:  bash truck.sh <results folder> [steps after it]
cd "$(dirname "$0")"; R=$1; mkdir -p "$R"
bash fresh.sh | tail -1; python -I -u main_pair.py Chapter2_1 2>&1 | tail -1
for i in 1 2 3 4; do QUICK=1 timeout 900 python -I -u -X utf8 route_walk.py 12 --stop-at c02_1_CultHouse=800 > "$R/to_truck_$i.txt" 2>&1; grep -q "STOP-AT" "$R/to_truck_$i.txt" && break; done
tail -1 "$R/to_truck_$i.txt"
timeout 600 python -I -X utf8 -u t_truck.py | tee "$R/truck.txt" | cut -c1-260
[ -n "$2" ] && { QUICK=1 SCENE_WAIT=300 timeout 3600 python -I -u -X utf8 route_walk.py "$2" --no-push-in-scene > "$R/on.txt" 2>&1; grep "^== \|^STOP\|died" "$R/on.txt" | cut -c1-200; }
