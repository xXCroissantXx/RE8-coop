#!/bin/bash
# baby_chase.sh [step] (dev only): fresh test games in House Beneviento's cellar with the baby out (step 1200 or later), both players in its corridor
cd "$(dirname "$0")"
bash fresh.sh | tail -1; python -I -u -X utf8 main_pair.py Chapter2_3 2>&1 | tail -1
timeout 110 python -I -X utf8 ff.py c02_3_Main ${1:-1200} | tail -1
for c in A B; do python -I v8bots.py lua $c "sdk.get_managed_singleton('app.EnvSceneManager'):call('requestOverrideCurrentRoom(System.String)', 'st14_030_Bedroom_Pr1B') return 1" >/dev/null; done; sleep 8
python -I v8bots.py lua A "return B.warp(-300.1, -22.8, -5.2)" | tail -1; python -I v8bots.py lua B "return B.warp(-301.5, -22.8, -5.2)" | tail -1; sleep 6
for c in A B; do python -I v8bots.py lua $c "sdk.get_managed_singleton('app.EnvSceneManager'):call('endOverrideCurrentRoom') return 1" >/dev/null; done; sleep 3      # (held to it, every other room stays dark, and its prompts away)
for c in A B; do echo "$c $(python -I -X utf8 v8bots.py lua $c '@snip/_babyline.lua' | tail -1)"; done
for c in A B; do python -I -X utf8 v8bots.py lua $c "@snip/${LABDOOR:-_labdoor_away}.lua" | tail -1; done
python -I -X utf8 v8bots.py lua A "@snip/_babylimit.lua" | tail -1
echo SETUP-DONE
