# three test games up with this folder's scripts (2026-12-22, parties of up to 4): A the host, B and C its guests, each at
# save slot $1 (3). C is the third copy (python -I make_copy2.py "C:\RE8-coop-test3").
cd "$(dirname "$0")"
export COOP8_THREE=1
python -I start_pair.py --down
python -I title_only.py A & python -I title_only.py B & python -I title_only.py C & wait
python -I v8bots.py lua A "coop8_join_force('host') return coop8_join_forced()"
python -I v8bots.py lua B "coop8_join_force('joiner') return coop8_join_forced()"
python -I v8bots.py lua C "coop8_join_force('joiner') return coop8_join_forced()"
python -I tps_continue.py A ${1:-3}
python -I load_slot.py B ${1:-3}
python -I load_slot.py C ${1:-3}
powershell -NoProfile -ExecutionPolicy Bypass -File mute_bots.ps1      # (a load can open a game's sound again)
