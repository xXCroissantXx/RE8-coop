#!/bin/bash
# lift_areas.sh <out folder> <name>;<chapter>;<x,y,z>;<button>;<next chapter>;<mode>[;<button back>] ... (dev only): fresh games for each ride
cd "$(dirname "$0")"; mkdir -p "$1"; o=$1; shift
for r in "$@"; do IFS=';' read -r n ch p b to m k <<< "$r"
    { bash fresh.sh | tail -1; timeout 200 python -I -X utf8 main_pair.py $ch | tail -1 | cut -c1-100; timeout 330 python -I -X utf8 -u t_lift_area.py $p $b $to $m $k; } > "$o/$n.txt" 2>&1
    echo "$(date +%T) $n: $(tail -1 "$o/$n.txt" | cut -c1-100) $(grep '^FAIL' "$o/$n.txt" | cut -c1-160 | tr '\n' '|')" >> "$o/lifts.txt"; done
