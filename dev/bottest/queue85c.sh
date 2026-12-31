#!/bin/bash
# queue85c.sh (dev only): the last check of v0.8.5 on its final code: the baby both ways, the whole check, the bosses that changed; results/q85d/
cd "$(dirname "$0")"; O=results/q85d; mkdir -p $O; Q=$O/summary.txt; : > $Q; s() { echo "$(date +%T) $*" >> $Q; }
{ bash baby_chase.sh; timeout 420 python -I -u -X utf8 t_baby.py caught2 caught near unseen both out; } > $O/baby.txt 2>&1; s "baby: $(tail -1 $O/baby.txt | cut -c1-250)"
{ LABDOOR=_labdoor_unlock bash baby_chase.sh; timeout 420 python -I -u -X utf8 t_baby.py hide out both unseen swap; } > $O/baby2.txt 2>&1; s "baby2: $(tail -1 $O/baby2.txt | cut -c1-250)"
for n in 1 2; do { bash baby_chase.sh 1500; timeout 400 python -I -u -X utf8 lift_escape.py; } > $O/lift$n.txt 2>&1; s "lift $n: PASS $(grep -c ^PASS $O/lift$n.txt) $(grep ^FAIL $O/lift$n.txt | cut -c1-200 | tr '\n' '~')"; done
bash night3.sh $O/night > /dev/null 2>&1; s "night3:"; grep "FAIL\|STOPPED\|suite_\|hostworld\|dmp\|<<<" $O/night/summary.txt | cut -c1-250 >> $Q
bash tough_bosses.sh $O/bosses more "mech dragon urias miranda" > /dev/null 2>&1; s "bosses:"; cut -c1-300 $O/bosses/summary.txt >> $Q
for w in A B; do bash fresh.sh > /dev/null 2>&1; timeout 700 python -I -X utf8 -u t_eveline.py $w > $O/eve_$w.txt 2>&1; s "eveline $w: $(grep "^FAIL\|^[A-Z]* [0-9]*/[0-9]*$" $O/eve_$w.txt | cut -c1-260 | tr '\n' '~')"; done
s "down: $(python -I start_pair.py --down | tail -1)"; ls -la --time-style=+%d_%H:%M /c/RE8-coop-test*/reframework_crash.dmp | cut -c36- >> $Q; echo QUEUE-DONE >> $Q
