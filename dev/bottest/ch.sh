cd "$(dirname "$0")"; python -I -u main_pair.py Chapter2_6 40.6 -32.5 82.0 2>&1 | tail -1
R=$(python -I -X utf8 - <<'P'
import sys; sys.path.insert(0,".")
from hwlib import lua,snip
print(lua("A",'SLOT_ON="^ItemUseCheck@40" '+snip("_slot_on.lua")), lua("A",'SLOT_PAT="^ItemUseCheck@40" '+snip("_slots.lua")))
P
); echo "$R" | cut -c1-300; K=$(echo "$R" | grep -o '| [0-9]*->' | head -1 | tr -dc 0-9); echo "key $K"; sed -i "s/CHURCHKEY/$K/" keydoors.sh
timeout 110 python -I -u t_keydoors.py "^ItemUseCheck@40" 40.6 -32.5 82.0 $K on first=B > results/soft/run/k_church.txt 2>&1; grep "FAIL\|PASS\|KEYDOOR" results/soft/run/k_church.txt | cut -c1-260
timeout 110 python -I -u t_slot.py "^st10_277_ArcheologicalArea04" -89.5 -39.0 87.2 room=auto on keeps first=B 2>&1 | grep "FAIL\|SLOT" | cut -c1-200
bash walk_main.sh Chapter2_3
