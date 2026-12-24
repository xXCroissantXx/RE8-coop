#!/bin/bash
# The Executioner's real fight, reached as a player does (his arena loads only on the way through the escape). bash exec_boss.sh <results folder>
cd "$(dirname "$0")"; R=$1; mkdir -p "$R"
bash fresh.sh | tail -1; python -I -u -X utf8 ch10_pair.py Chapter10_1 | tail -1
CH=Chapter10_1 SKIP=1 QUICK=1 timeout 900 python -I -u -X utf8 route_walk.py 90 --stop-at c10_1_Main=2100 > "$R/walk_10_1.txt" 2>&1
echo "walk: $(grep -c '^== ' "$R/walk_10_1.txt") steps, $(grep -c STUCK "$R/walk_10_1.txt") stuck; $(tail -1 "$R/walk_10_1.txt" | cut -c1-200)"
RESUME=1 timeout 800 python -I -X utf8 -u t_exec_boss.py > "$R/exec_boss.txt" 2>&1; cut -c1-330 "$R/exec_boss.txt" | tail -60
