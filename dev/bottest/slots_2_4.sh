#!/bin/bash
# slots_2_4.sh (dev only): every place at the reservoir that takes an item, used by one of two linked players (~5 min): results/soft/run/d_*.txt
cd "$(dirname "$0")"; O=results/soft/run; mkdir -p $O
python -I -u main_pair.py Chapter2_4 -77.9 -62.2 344.6 2>&1 | tail -1
python -I reload.py AB gimmicks | tail -1
t() { n=$1; shift; timeout 110 python -I -u t_slot.py "$@" > $O/d_$n.txt 2>&1; echo "$n: $(tail -1 $O/d_$n.txt | cut -c1-200)"; grep "^FAIL" $O/d_$n.txt | cut -c1-260; }
t mill2 "^sm80_262_Windmill_00_ItemSet" -77.9 -62.2 344.6 "room=^st13_" on node=InteractCheck2 keeps
t mill1 "^fsm_ItemSet" -62.8 -62.2 282.0 on node=InteractCheck first=B keeps
t landing "^sm84_105_Wharf" -79.7 -70.0 239.0 on keeps
t gate "^ItemUseCheck" -9.0 -70.0 260.1 on first=B keeps
