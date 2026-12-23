#!/bin/bash
# last_061.sh (dev only): the longer live checks after v0.6.0, no keyboard: bash last_061.sh <results folder>
cd "$(dirname "$0")"; O="$1"; mkdir -p "$O"
for w in rose main; do { bash fresh.sh | tail -1; timeout 420 python -I -u t_other_story.py $w; } > "$O/other_$w.txt" 2>&1; echo "$(date +%T) other $w: $(tail -1 "$O/other_$w.txt" | cut -c1-200)" >> "$O/summary.txt"; done
{ bash three.sh | tail -2; COOP8_THREE=1 timeout 400 python -I -u t_three_fight.py; COOP8_THREE=1 python -I start_pair.py --down | tail -1; } > "$O/three.txt" 2>&1; echo "$(date +%T) three: $(grep "FAIL\|==\|PASS all\|[0-9]/[0-9]" "$O/three.txt" | tail -3 | cut -c1-200 | tr '\n' '|')" >> "$O/summary.txt"
bash sweep_rose.sh "$O/rose" 60 Chapter10_1 Chapter10_2_2 >> "$O/summary.txt" 2>&1
echo ALLDONE >> "$O/summary.txt"; cat "$O/summary.txt"
