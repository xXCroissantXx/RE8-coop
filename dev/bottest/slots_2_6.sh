#!/bin/bash
# slots_2_6.sh (dev only): the village's places that take an item, used by one of two linked players (~8 min): results/soft/run/f_*.txt
cd "$(dirname "$0")"; O=results/soft/run; mkdir -p $O
python -I -u main_pair.py Chapter2_6 22.5 -40.6 114.6 2>&1 | tail -1
python -I reload.py AB gimmicks hostworld | tail -1
t() { n=$1; shift; timeout 110 python -I -u t_slot.py "$@" > $O/f_$n.txt 2>&1; echo "$n: $(tail -1 $O/f_$n.txt | cut -c1-200)"; grep "^FAIL" $O/f_$n.txt | cut -c1-260; }
t wells "^Fsm_ItemUse@" 22.5 -40.6 114.6 keeps spread=-3
t crankdoor "^sm81_125_CrankDoor" -2.5 -40.5 229.5 keeps spread=-2 first=B
t pedestal "^sm80_211_4NoblePedestal" -33.0 -33.8 100.9 one
t wire "^sm80_420_BarbedWire" 90.9 -28.0 104.8 on first=B keeps
t dig "^st10_277_ArcheologicalArea04" -89.5 -39.0 87.2 room=auto on
t music "^ItemUseCheck@20" 20.6 -42.3 145.4 on first=B keeps
t luiza "^ItemUseCheck@28" 28.8 -32.3 66.0 on keeps
