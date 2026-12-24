#!/bin/bash
# mech_down.sh (dev only): fresh games, both in their mechs, t_mech_down.py (~3 min)
cd "$(dirname "$0")"
bash fresh.sh | tail -2 | cut -c1-120
python -I -X utf8 mech_run.py out 2>&1 | tail -2 | cut -c1-160
python -I -X utf8 -u t_mech_down.py > results/soft/t_mech_down.txt 2>&1; cut -c1-300 results/soft/t_mech_down.txt
