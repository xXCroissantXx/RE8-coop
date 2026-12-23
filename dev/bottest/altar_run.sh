#!/bin/bash
# altar_run.sh (dev only, 2026-12-23): the checks after the altar's fix: bash altar_run.sh <results folder>
cd "$(dirname "$0")"; O="$1"; mkdir -p "$O"
say() { echo "$(date +%T) $1: $(grep "FAIL\|TIMEOUT\|^[A-Z0-9]* *==\|passed\|[0-9]*/[0-9]*$" "$2" | tail -${3:-2} | cut -c1-240 | tr '\n' '|')" >> "$O/summary.txt"; }
{ bash fresh.sh | tail -1; timeout 200 python -I -u ch10_pair.py Chapter10_1 | tail -1; timeout 300 python -I -u t_rose_altar.py; } > "$O/altar.txt" 2>&1; say altar "$O/altar.txt"
{ bash fresh.sh | tail -1; timeout 200 python -I -u ch10_pair.py Chapter10_1 | tail -1; timeout 300 python -I -u t_rose_masks.py; } > "$O/masks.txt" 2>&1; say masks "$O/masks.txt"
{ bash suite_setup.sh | tail -1 | cut -c1-120; timeout 90 python -I -u t_marks.py; timeout 60 python -I -u t_marks_slots.py; } > "$O/marks.txt" 2>&1; say marks "$O/marks.txt" 4
bash suite_setup.sh > "$O/setup.txt" 2>&1
for c in B A; do python -I -u run_tests.py $c > "$O/suite_$c.txt" 2>&1; say "suite $c" "$O/suite_$c.txt" 8; done
python -I start_pair.py --down | tail -1 >> "$O/summary.txt"
echo ALLDONE >> "$O/summary.txt"; cat "$O/summary.txt"
