#!/bin/bash
# night3.sh (dev only): the whole check before a version is offered (~1 h 45): bash night3.sh <results folder>
cd "$(dirname "$0")"; O="$1"; mkdir -p "$O"
say() { echo "$(date +%T) $1: $(grep "FAIL\|TIMEOUT\|Traceback\|== .*PASS\|[0-9]*/[0-9]*$" "$O/$1.txt" | tail -${2:-3} | cut -c1-240 | tr '\n' '|')$(n=$(grep -c "^FAIL\|^  *FAIL" "$O/$1.txt"); [ "$n" -gt 0 ] && echo " <<< $n FAIL lines")" >> "$O/summary.txt"
    if grep -q "^FAIL\|TIMEOUT\|Traceback" "$O/$1.txt"; then for d in "" 2 3; do cp "/c/RE8-coop-test$d/re2_framework_log.txt" "$O/$1.log_test$d.txt" 2>/dev/null; done; fi; }   # (the next start overwrites the games' logs)
for c in A B; do bash suite_setup.sh > "$O/setup_$c.txt" 2>&1; python -I -u run_tests.py $c > "$O/suite_$c.txt" 2>&1; say suite_$c 8; done
{ bash fresh.sh | tail -1; python -I tps_continue.py A 3 | tail -1; python -I load_slot.py B 3 | tail -1; timeout 200 python -I -X utf8 -u t_sprint_stop.py; } > "$O/sprint_stop.txt" 2>&1; say sprint_stop
{ timeout 90 python -I -X utf8 -u t_minimize.py; timeout 60 python -I -X utf8 -u t_minimize_seen.py; for c in A B; do timeout 60 python -I -X utf8 -u t_ladder_down.py $c; done; } > "$O/minimize_ladder.txt" 2>&1; say minimize_ladder 6      # (the same two games)
{ bash fresh.sh | tail -1; timeout 200 python -I -X utf8 main_pair.py Chapter2_6 | tail -1; timeout 240 python -I -X utf8 -u lift_back.py AA 12; bash fresh.sh | tail -1; timeout 200 python -I -X utf8 main_pair.py Chapter2_6 | tail -1; timeout 330 python -I -X utf8 -u t_lift_area.py -241.7,-35.9,44.2 To2F Chapter2_3 after; } > "$O/lifts.txt" 2>&1; say lifts 4      # (the reservoir's down and up together, Beneviento's one after the other)
bash mech_all.sh > "$O/mech_all.txt" 2>&1; say mech_all 6
bash mech_down.sh > "$O/mech_down.txt" 2>&1; say mech_down 6
bash own_all.sh > "$O/own_all.txt" 2>&1; say own_all 8
{ bash suite_setup.sh | tail -1; timeout 90 python -I -u t_marks.py; timeout 60 python -I -u t_marks_slots.py; timeout 200 python -I -X utf8 -u t_press_off.py; } > "$O/press_marks.txt" 2>&1; say press_marks 5
{ bash suite_setup.sh | tail -1; timeout 400 python -I -X utf8 -u t_hostworld_play.py; } > "$O/hostworld.txt" 2>&1; say hostworld 4
{ bash fresh.sh | tail -1; timeout 500 python -I -X utf8 -u t_cut_gate.py; } > "$O/cut_gate.txt" 2>&1; say cut_gate 4
{ bash fresh.sh | tail -1; timeout 200 python -I -u ch10_pair.py Chapter10_1 | tail -1; timeout 300 python -I -u t_rose_altar.py; } > "$O/altar.txt" 2>&1; say altar
{ bash fresh.sh | tail -1; timeout 200 python -I -u ch10_pair.py Chapter10_1 | tail -1; timeout 300 python -I -u t_rose_masks.py; } > "$O/masks.txt" 2>&1; say masks
{ bash fresh.sh | tail -1; timeout 200 python -I -u ch10_pair.py Chapter10_2_5 | tail -1; timeout 400 python -I -X utf8 -u t_rose_dolls.py; } > "$O/dolls.txt" 2>&1; say dolls
bash m_all.sh "$O/mercs" > /dev/null 2>&1; echo "$(date +%T) mercs:" >> "$O/summary.txt"; cat "$O/mercs/summary.txt" >> "$O/summary.txt"
{ export COOP8_THREE=1; bash three.sh | tail -2; timeout 400 python -I -X utf8 -u t_three.py; timeout 200 python -I -X utf8 -u t_three_hits.py; timeout 300 python -I -X utf8 -u t_three_fight.py; python -I start_pair.py --down | tail -1; } > "$O/three.txt" 2>&1; say three 6
unset COOP8_THREE; grep -h -a "coop8_[a-z]*\] .*rror" /c/RE8-coop-test/re2_framework_log*.txt /c/RE8-coop-test2/re2_framework_log*.txt | cut -c40-200 | sort | uniq -c | sort -rn | head >> "$O/summary.txt"
ls -la --time-style=+%F_%H:%M /c/RE8-coop-test*/reframework_crash.dmp | cut -c36- >> "$O/summary.txt"; for f in setup_A:. suite_A:"^== " suite_B:"^== " lifts:LIFT_AREA mech_all:MECH_END mech_down:"MECH_DOWN [0-9]" press_marks:PRESS_OFF hostworld:"^THWP" cut_gate:"TCG [0-9]" altar:"^PASS [0-9]" masks:"^== " dolls:"^== " three:"saves unchanged"; do
  grep -q -a -- "${f#*:}" "$O/${f%%:*}.txt" || echo "STOPPED HALFWAY: ${f%%:*} (its last line never came)" >> "$O/summary.txt"; done
echo ALLDONE >> "$O/summary.txt"; cat "$O/summary.txt"
