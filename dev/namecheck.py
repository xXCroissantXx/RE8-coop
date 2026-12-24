"""namecheck.py (dev only): every game field and method the scripts name must exist in the game's own type list (REFramework reads a wrong
name as nil, silently: a fix did nothing for a day, 2026-12-23). python -I dev/namecheck.py <slim.pkl>"""
import glob, os, pickle, re, sys
D = pickle.load(open(sys.argv[1], "rb"))
fields, methods = set(), set()
for t, v in D.items():
    f = v.get("fields") or v.get("F") or {} if isinstance(v, dict) else v[1]
    m = v.get("methods") or v.get("M") or {} if isinstance(v, dict) else v[2]
    fields.update(str(x if isinstance(x, str) else x[0]) for x in f)
    methods.update(re.sub(r"\d+$", "", str(x if isinstance(x, str) else x[0]).split("(")[0]) for x in m)
bad = 0
for p in sorted(glob.glob(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "reframework", "autorun", "*.lua"))):
    for n, line in enumerate(open(p, encoding="utf-8"), 1):
        code = line.split("--")[0]
        for w in re.findall(r'(?:get_field|set_field)\(\s*"([^"]+)"', code) + re.findall(r'\.[gs]et_field,\s*[\w.]+,\s*"([^"]+)"', code):
            if w not in fields: print("field ", os.path.basename(p), n, w); bad += 1
        for w in re.findall(r':call\(\s*"([^"]+)"', code) + re.findall(r'\.call,\s*[\w.]+,\s*"([^"]+)"', code) + re.findall(r'get_method\(\s*"([^"]+)"', code):
            k = w.split("(")[0]
            if k not in methods and re.sub(r"\d+$", "", k) not in methods: print("method", os.path.basename(p), n, w); bad += 1
        for w in re.findall(r'(?:typeof|find_type_definition|create_instance)\(\s*"((?:app|via)\.[^"]+)"', code):
            if w not in D: print("type  ", os.path.basename(p), n, w); bad += 1
print(bad, "names not in the game;", len(fields), "fields", len(methods), "methods known")
