# both test games up with this folder's scripts: A at slot 3 in third person, B at slot 3
cd "$(dirname "$0")"
python -I start_pair.py --down
python -I title_only.py A & python -I title_only.py B & wait
python -I tps_continue.py A 3
python -I load_slot.py B 3
