"""shelf_try.py (dev only): python shelf_try.py A|B "<lua before the snip>" <snip> : one snip in one copy, its whole answer"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from story_run import src, lua
print(sys.argv[1], lua(sys.argv[1], sys.argv[2] + " " + src(os.path.join("snip", sys.argv[3])))[1].strip())
