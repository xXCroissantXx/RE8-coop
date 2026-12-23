#!/bin/bash
# all_061.sh (dev only): every check of the work after v0.6.0 that needs no keyboard, one after another: bash all_061.sh <results folder>
cd "$(dirname "$0")"; O="$1"; mkdir -p "$O"
say() { echo "$(date +%T) $1: $(grep "FAIL\|TIMEOUT\|^[A-Z]* *==\|passed" "$2" | tail -${3:-2} | cut -c1-240 | tr '\n' '|')" >> "$O/summary.txt"; }
pair() { bash fresh.sh | tail -1; timeout 200 python -I -u ch10_pair.py "$1" | tail -1; }
for r in 1 2 3; do { pair Chapter10_2_5; timeout 420 python -I -u t_rose_dolls.py; } > "$O/dolls$r.txt" 2>&1; python -I dolls_log.py "$O/dolls_log$r.txt"; say "dolls $r" "$O/dolls$r.txt"; done
{ bash suite_setup.sh | tail -2 | cut -c1-160; timeout 120 python -I -u t_rocket.py; } > "$O/rocket.txt" 2>&1; say rocket "$O/rocket.txt"
bash suite_setup.sh > "$O/setup.txt" 2>&1
for c in B A; do python -I -u run_tests.py $c > "$O/suite_$c.txt" 2>&1; say "suite $c" "$O/suite_$c.txt" 8; done
{ pair Chapter10_2_1; timeout 300 python -I -u t_elevator.py together; } > "$O/lift.txt" 2>&1; say lift "$O/lift.txt"
{ bash fresh.sh | tail -1; timeout 400 python -I -u t_ch10_fight.py Chapter10_3 13 -41 112; timeout 90 python -I -u t_put_away.py; } > "$O/fight.txt" 2>&1; say fight "$O/fight.txt" 4
bash m_all.sh "$O/mercs" > "$O/mercs.txt" 2>&1; echo "$(date +%T) mercs done" >> "$O/summary.txt"
echo ALLDONE >> "$O/summary.txt"; cat "$O/summary.txt"; [ -f "$O/mercs/summary.txt" ] && cat "$O/mercs/summary.txt"
