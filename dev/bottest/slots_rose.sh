#!/bin/bash
# slots_rose.sh (dev only): every place of Shadows of Rose that takes an item: results/soft/kinds_Chapter10_*.txt
cd "$(dirname "$0")"
for ch in 10_1 10_2_1 10_2_2 10_2_3 10_2_4 10_2_5 10_3 10_4 10_5; do timeout 240 python -I -u slot_list.py B Chapter$ch "^st%d" 2>&1 | grep "^==\| | \|gone\|NOT\|rror"; done
