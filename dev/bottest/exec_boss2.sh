#!/bin/bash
# As exec_boss.sh, with a stop at the wine cellar's hidden door (its scene at main 400): is it open in both? bash exec_boss2.sh <results folder>
cd "$(dirname "$0")"; R=$1; mkdir -p "$R"
W="env CH=Chapter10_1 SKIP=1 QUICK=1 timeout 900 python -I -u -X utf8 route_walk.py 90 --stop-at"
bash fresh.sh | tail -1; python -I -u -X utf8 ch10_pair.py Chapter10_1 | tail -1
$W c10_1_Main=500 > "$R/walk_a.txt" 2>&1; tail -2 "$R/walk_a.txt" | cut -c1-200
for c in A B; do python -I -X utf8 v8bots.py lua $c "return B.warp(-62.5, -14.6, -34.5)" | tail -1; done; sleep 9
for c in A B; do echo "== shelf $c"; python -I -X utf8 v8bots.py lua $c "SH_PAT='WineBarrelShelf' $(cat snip/_shelf.lua)" | cut -c1-520; python -I winshot.py $c "$R/shelf_$c.png" 0.5 | cut -c1-90; done
$W c10_1_Main=2100 > "$R/walk_b.txt" 2>&1
echo "walk: $(cat "$R"/walk_[ab].txt | grep -c '^== ') steps, $(cat "$R"/walk_[ab].txt | grep -c STUCK) stuck"
RESUME=1 timeout 800 python -I -X utf8 -u t_exec_boss.py > "$R/exec_boss.txt" 2>&1; cut -c1-330 "$R/exec_boss.txt" | tail -40
