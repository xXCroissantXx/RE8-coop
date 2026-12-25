#!/bin/bash
# fix_check.sh <results folder> (dev): after a change to the props' states: both suites, the cutter gate, Rose's altar and masks, marks (~40 min)
cd "$(dirname "$0")"; O="$1"; mkdir -p "$O"
say() { echo "$(date +%T) $1: $(grep "FAIL\|TIMEOUT\|Traceback\|== .*PASS\|[0-9]*/[0-9]*$" "$O/$1.txt" | tail -${2:-3} | cut -c1-240 | tr '\n' '|')" >> "$O/summary.txt"; }
for c in A B; do bash suite_setup.sh > "$O/setup_$c.txt" 2>&1; python -I -u run_tests.py $c > "$O/suite_$c.txt" 2>&1; say suite_$c 8; done
{ bash suite_setup.sh | tail -1; timeout 90 python -I -u t_marks.py; timeout 60 python -I -u t_marks_slots.py; } > "$O/marks.txt" 2>&1; say marks
{ bash fresh.sh | tail -1; timeout 500 python -I -X utf8 -u t_cut_gate.py; } > "$O/cut_gate.txt" 2>&1; say cut_gate 4
{ bash fresh.sh | tail -1; timeout 400 python -I -X utf8 -u t_door_event.py; } > "$O/door_event.txt" 2>&1; say door_event 4
{ bash fresh.sh | tail -1; timeout 200 python -I -u ch10_pair.py Chapter10_1 | tail -1; timeout 300 python -I -u t_rose_altar.py; } > "$O/altar.txt" 2>&1; say altar
{ bash fresh.sh | tail -1; timeout 200 python -I -u ch10_pair.py Chapter10_1 | tail -1; timeout 300 python -I -u t_rose_masks.py; } > "$O/masks.txt" 2>&1; say masks
grep -h -a "coop8_[a-z]*\] .*rror" /c/RE8-coop-test/re2_framework_log*.txt /c/RE8-coop-test2/re2_framework_log*.txt | cut -c40-200 | sort | uniq -c | sort -rn | head >> "$O/summary.txt"
cat "$O/summary.txt"
