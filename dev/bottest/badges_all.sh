#!/bin/bash
# what coop8_badges.lua writes: a won stage (from a lost one's result screen), then the story's end.  bash badges_all.sh <folder>
cd "$(dirname "$0")"; R=$1
python -I -X utf8 -c "
import sys; sys.path.insert(0, '.')
from t_mercs_end_lib import *
host = 'B' if lua('B', \"return tostring(coop8_enemies_is_host())\") == 'true' else 'A'
print('restart', menu_call(host, RESTART)); print(until('AB', lambda s: s.flow in (1, 17) and s.play, 40))" > "$R/won.txt" 2>&1
timeout 300 python -I -u t_mercs_whole.py AB >> "$R/won.txt" 2>&1; python -I -X utf8 t_badges.py look mercenaries >> "$R/won.txt" 2>&1
bash fresh.sh > "$R/story.txt" 2>&1; timeout 1500 python -I -X utf8 -u t_chapter_story.py Chapter3_2 norestart >> "$R/story.txt" 2>&1
sleep 12; python -I -X utf8 t_badges.py look story > "$R/story_look.txt" 2>&1; echo DONE >> "$R/story_look.txt"
