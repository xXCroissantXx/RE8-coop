# four test games up (2026-12-23, a full party): as three.sh, D the fourth copy (python -I make_copy2.py "C:\RE8-coop-test4").
# One after the other, muted as soon as each has sound; graphics at their lowest (lowgfx.py; off again after).
cd "$(dirname "$0")"
export COOP8_FOUR=1
python -I start_pair.py --down
python -I lowgfx.py on
for c in A B C D; do python -I title_only.py $c; done
python -I v8bots.py lua A "coop8_join_force('host') return coop8_join_forced()"
for c in B C D; do python -I v8bots.py lua $c "coop8_join_force('joiner') return coop8_join_forced()"; done
python -I tps_continue.py A ${1:-3}
for c in B C D; do python -I load_slot.py $c ${1:-3}; done
powershell -NoProfile -ExecutionPolicy Bypass -File mute_bots.ps1      # (a load can open a game's sound again)
