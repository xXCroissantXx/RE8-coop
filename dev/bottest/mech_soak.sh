#!/bin/bash
# mech_soak.sh <results folder> <rounds> (dev only): mech_down.sh again and again, every round's output, pictures and logs kept
cd "$(dirname "$0")"; mkdir -p "$1"
for i in $(seq 1 "$2"); do
    rm -f results/soft/mech_down_still_A.png results/soft/mech_down_still_B.png
    bash mech_down.sh > "$1/r$i.txt" 2>&1
    for c in "" 2; do cp /c/RE8-coop-test$c/re2_framework_log.txt "$1/log$i-test$c.txt"; done
    for p in A B; do [ -f results/soft/mech_down_still_$p.png ] && cp results/soft/mech_down_still_$p.png "$1/r$i-still-$p.png"; done
    echo "$(date +%T) $i: $(grep -c PASS "$1/r$i.txt") pass $(grep -c FAIL "$1/r$i.txt") fail | $(tail -1 "$1/r$i.txt" | cut -c1-120)" >> "$1/summary.txt"
done
