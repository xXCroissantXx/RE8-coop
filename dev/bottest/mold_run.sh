#!/bin/bash
# mold_run.sh <out> (dev only): t_mold.py on fresh games (~3 min)
cd "$(dirname "$0")"; bash fresh.sh | tail -1; python -I -u main_pair.py Chapter2_5 -242.8 -110.4 211.0 | tail -1
python -I reload.py AB gimmicks | tail -1; python -I -X utf8 v8bots.py lua B "@snip/t_slot_event_rules.lua" | grep "FAIL\|PASS all"
timeout 220 python -I -u t_mold.py > results/soft/run/$1.txt 2>&1; tail -n +4 results/soft/run/$1.txt | cut -c1-260
