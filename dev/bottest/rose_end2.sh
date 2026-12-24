#!/bin/bash
# the Executioner's real fight, then Rose's last boss answered by B. bash rose_end2.sh <results folder>
R=$1; mkdir -p "$R"
bash fresh.sh | tail -1; timeout 1300 python -I -X utf8 -u t_exec_boss.py > "$R/exec_boss.txt" 2>&1; cut -c1-420 "$R/exec_boss.txt" | tail -45
bash fresh.sh | tail -1; timeout 700 python -I -X utf8 -u t_eveline.py B > "$R/eveline_B.txt" 2>&1; grep "PASS\|FAIL\|EVEL\|answers\|holds\|main\|rror" "$R/eveline_B.txt" | cut -c1-200
