import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import v8bots
code = sys.argv[2]
if code.startswith("@"): code = open(code[1:], encoding="utf-8").read()
for c in sys.argv[1]:
    print(c, v8bots.lua(c, code, 30)[1])
