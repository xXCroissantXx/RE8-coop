#!/bin/bash
# dump.sh A "app.X,app.Y" [n]  -> prints coop8_out.txt
c=$1; d="C:/Program Files (x86)/Steam/steamapps/common/Resident Evil Village BIOHAZARD VILLAGE"; [ "$c" = B ] && d="C:/RE8-coop-test"
list=$(echo "$2" | sed 's/,/", "/g')
{ echo "DUMP = { \"$list\" } DUMP_N = ${3:-2} DUMP_NO_METHODS = ${4:-nil}"; cat snip/obj_dump.lua; } > snip/_dump.lua
python v8bots.py lua $c @snip/_dump.lua 30 >/dev/null && cat "$d/reframework/data/coop8_out.txt"
