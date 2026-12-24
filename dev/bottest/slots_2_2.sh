#!/bin/bash
# slots_2_2.sh (dev only): every place in the castle that takes an item, used by one of two linked players (~5 min): results/soft/run/c_*.txt
cd "$(dirname "$0")"; O=results/soft/run; mkdir -p $O
python -I -u main_pair.py Chapter2_2 -88.3 -11.9 -30.0 2>&1 | tail -1
python -I reload.py AB gimmicks | tail -1
t() { n=$1; shift; timeout 110 python -I -u t_slot.py "$@" > $O/c_$n.txt 2>&1; echo "$n: $(tail -1 $O/c_$n.txt | cut -c1-200)"; grep "^FAIL" $O/c_$n.txt | cut -c1-230; }
t masks "^Fsm_ItemSet_" -88.3 -11.9 -30.0 "room=^st11_007_" on node=InteractCheck
t display "^st03_DeathMaskSet" -64.9 -5.0 -4.0 "room=^st11_037_" first=B
t bottle "^sm80_213_BottleShelf" -42.1 -5.0 -22.6 "room=^st11_041_"
t shutter "^sm81_070_PrisonDoor_00_LockShutter" -27.8 -5.0 -39.6 "room=^st11_052_" first=B keeps
t minikey1 "^sm80_002_KeyHoleParts_01_MiniKey@%-42" -42.4 -9.4 -44.6 "room=^st11_102_" keeps
t minikey2 "^sm80_002_KeyHoleParts_01_MiniKey@%-5" -5.5 -4.4 -55.8 "room=^st11_029_" first=B keeps
t domino "^sm82_013_GimmikBoxBase_00_Domi" -91.9 -13.0 -14.4 "room=^st11_025_"
