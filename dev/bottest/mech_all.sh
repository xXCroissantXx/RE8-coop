#!/bin/bash
# mech_all.sh (dev only): Heisenberg's mech fight on fresh games, start to the part on foot (~5 min): results/soft/t_mech.txt
cd "$(dirname "$0")"; mkdir -p results/soft
bash fresh.sh | tail -3
python -I -X utf8 mech_run.py out > results/soft/mech_run.txt 2>&1; tail -2 results/soft/mech_run.txt | cut -c1-200
for c in A B; do for t in t_mech_rules t_hit_sum t_hurt_rules t_press_rules; do echo "$c $t $(python -I -X utf8 v8bots.py lua $c @snip/$t.lua | tail -1)"; done; done
python -I -X utf8 t_mech.py > results/soft/t_mech.txt 2>&1; tail -30 results/soft/t_mech.txt | cut -c1-260
echo "FAIL the end was not run" > results/soft/t_mech_end.txt      # (else an older run's lines were shown as this one's)
grep -q "^MECH 5/5" results/soft/t_mech.txt && python -I -X utf8 -u t_mech_end.py $1 > results/soft/t_mech_end.txt 2>&1; tail -9 results/soft/t_mech_end.txt | cut -c1-260
