#!/bin/bash
# two_scenes.sh <folder> near|far|zero (dev probe): fresh games; the first house's scene, then the end of the siege, the players standing there (near) or
# where the walk leaves them (far: 25-40 m off, as a pushed story step does)
cd "$(dirname "$0")"; O=$1/$2; mkdir -p "$O"
bash fresh.sh | tail -1; python -I -u main_pair.py Chapter2_1 2>&1 | tail -1
W() { QUICK=1 timeout 700 python -I -u -X utf8 route_walk.py 24 --stop-at $1 > "$O/walk_$2.txt" 2>&1; grep "STOP-AT" "$O/walk_$2.txt"; }
W c02_1_BarnMain=110 1; timeout 300 python -I -X utf8 t_house_look.py "$O/house" $([ $2 = near ] && echo 25 || echo 0)
W c02_1_BarnMain=500 2; timeout 260 python -I -X utf8 -u t_barn_end.py "$O/barn" $2
