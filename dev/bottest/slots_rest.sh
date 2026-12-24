#!/bin/bash
# slots_rest.sh (dev only): the item slots of the chapters not walked (~8 min): results/soft/kinds_<chapter>.txt
cd "$(dirname "$0")"
timeout 170 python -I -u slot_list.py B Chapter2_5 "^st15_" "^st06_" 2>&1 | cut -c1-260
timeout 150 python -I -u slot_list.py B Chapter2_7 "^st15_" "^st17_" 2>&1 | cut -c1-260
timeout 150 python -I -u slot_list.py B Chapter3_1 "^st17_" 2>&1 | cut -c1-260
timeout 150 python -I -u slot_list.py B Chapter3_2 "^st17_" "^st10_" 2>&1 | cut -c1-260
timeout 150 python -I -u slot_list.py B Chapter2_1 "^st10_" 2>&1 | cut -c1-260
