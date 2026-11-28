"""chapter_jump.py (dev only): the chapter switcher for testing (Molded Together has one in its co-op menu).

    python -I chapter_jump.py next            the chapter after this one
    python -I chapter_jump.py Chapter3        keep going until that chapter is loaded

How (all found 2026-11-27, NOTES.md): copy A fast-forwards its chapter's main story flow (c<nn>_<n>_Main) to its last
node with the game's own "next" (ff.py: scenes skipped, never pushed mid-scene; copy B follows through the mod's story
sharing). The last node's folder holds an app.ChapterStartRequest whose ChapterStartActionParameter carries
ChapterNameHash = MurmurHash3-x86-32 (seed 0xFFFFFFFF) of the next chapter's name in UTF-16 ("Chapter2_2" ->
2300873033). If the game doesn't change chapter by itself, A asks for it with
ChapterFolderController.requestChangeChapter_InGame(this chapter, next chapter); B follows (mod's chapter sharing).
Saving stays blocked in both copies (dev save guard).
"""
import os, subprocess, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots


def mm3(data, seed=0xFFFFFFFF):
    c1, c2 = 0xcc9e2d51, 0x1b873593
    h, n = seed, len(data) // 4
    for i in range(n):
        k = int.from_bytes(data[i * 4:i * 4 + 4], "little")
        k = (k * c1) & 0xffffffff; k = ((k << 15) | (k >> 17)) & 0xffffffff; k = (k * c2) & 0xffffffff
        h ^= k; h = ((h << 13) | (h >> 19)) & 0xffffffff; h = (h * 5 + 0xe6546b64) & 0xffffffff
    t, k = data[n * 4:], 0
    if len(t) >= 3: k ^= t[2] << 16
    if len(t) >= 2: k ^= t[1] << 8
    if len(t) >= 1:
        k ^= t[0]; k = (k * c1) & 0xffffffff; k = ((k << 15) | (k >> 17)) & 0xffffffff; k = (k * c2) & 0xffffffff; h ^= k
    h ^= len(data); h ^= h >> 16; h = (h * 0x85ebca6b) & 0xffffffff; h ^= h >> 13; h = (h * 0xc2b2ae35) & 0xffffffff; h ^= h >> 16
    return h


NAMES = {mm3(n.encode("utf-16-le")): n for n in
         [f"Chapter{a}" for a in range(0, 15)] + [f"Chapter{a}_{b}" for a in range(0, 15) for b in range(0, 10)]}


def rank(ch):
    import re
    m = re.match(r"^Chapter(\d+)_?(\d*)$", ch or "")
    return int(m.group(1)) * 100 + (int(m.group(2)) if m and m.group(2) else 0) if m else 0


def lua(c, code, t=20):
    return v8bots.lua(c, code, t)


def current(c="A"):
    """(chapter, main flow, main node) from the loaded story flows."""
    ok, t = lua(c, "local o={} for k,v in pairs(coop8_story_flows()) do o[#o+1]=k..'='..tostring(v) end return table.concat(o,' ')")
    if not ok:
        return None, None, None
    flows = dict(p.split("=") for p in t.split() if "=" in p)
    mains = [f for f in flows if f.endswith("_Main")]
    if not mains:
        return None, None, None
    import re
    f = sorted(mains)[-1]
    m = re.match(r"^c0?(\d+)_(\d)_", f) or re.match(r"^c0?(\d+)_", f)
    ch = "Chapter" + m.group(1) + (("_" + m.group(2)) if m.lastindex and m.lastindex >= 2 else "")
    return ch, f, flows[f]


def last_node(flow):
    ok, t = lua("A", f'''local bt=nil for _,c in ipairs(B.find_all("app.LevelFlowController")) do if c:call("get_GameObject"):call("get_Name")=="{flow}" then bt=c:get_field("FSM") end end
if not bt then return "?" end local best=-1 for _,n in ipairs(bt:get_tree(0):get_tree_object():get_nodes()) do local v=tonumber(n:get_full_name()) if v and v>best then best=v end end return tostring(best)''')
    return t.strip() if ok else "?"


def next_hash():
    ok, t = lua("A", '''local o={} for _,c in ipairs(B.find_all("app.ChapterStartActionParameter")) do local p=c:get_field("param") for i=0,(p and p:call("get_Count") or 0)-1 do local d=p:call("get_Item",i) local h=d:get_field("ChapterNameHash") if h then o[#o+1]=tostring(h) end end end return table.concat(o," ")''')
    return [int(x) for x in t.split()] if ok and t.strip() else []


def jump_state(c):
    """the in-game chapter jump's step (Rno) and whether it still runs; a jump stuck on one step left the games
    with no story loaded and Ethan's cuffed hands on a grey screen (2026-11-27, 2_4 -> 2_6, Rno 9)."""
    ok, t = lua(c, 'local c=B.find_all("app.ChapterFolderController")[1] return tostring(c:get_field("Rno"))..' 
                   '" running="..tostring(c:call("get_isRunningInGameChapterJump"))', 10)
    return t.strip() if ok else "?"


def step():
    ch, flow, node = current()
    if not ch:
        print("A doesn't answer"); return None
    end = last_node(flow)
    print(f"{ch}: {flow} on {node}, last node {end}")
    if node != end:
        r = subprocess.run([sys.executable, "-I", os.path.join(HERE, "ff.py"), flow, end], capture_output=True, text=True, timeout=2400)
        print("   " + (r.stdout.strip().splitlines() or ["?"])[-1])
    for _ in range(20):                      # does the game go on by itself?
        time.sleep(1)
        c2, _, _ = current()
        if c2 and c2 != ch:
            print(f"   the game went on to {c2} by itself"); return c2
    hs = next_hash()
    # any named chapter other than this one (the hub Chapter2_6 leads to 2_3 / 2_4..., lower numbers)
    nxt = next((NAMES[h] for h in hs if h in NAMES and NAMES[h] != ch), None)
    if not nxt:
        print(f"   no next chapter found (hashes {hs})"); return None
    ok, t = lua("A", f'local c=B.find_all("app.ChapterFolderController")[1] c:call("requestChangeChapter_InGame","{ch}","{nxt}") return "asked"')
    print(f"   asked for {nxt}: {t.strip()}")
    for _ in range(60):
        time.sleep(1)
        ca, _, _ = current("A")
        cb, _, _ = current("B")
        if ca == nxt and cb == nxt:
            print(f"   both games in {nxt}"); return nxt
    print(f"   A in {current('A')[0]}, B in {current('B')[0]} after 60 s; jump A: {jump_state('A')}, B: {jump_state('B')}")
    return current("A")[0]


def main(argv):
    target = argv[1] if len(argv) > 1 else "next"
    for c in "AB":
        lua(c, open(os.path.join(HERE, "bot_prelude.lua"), encoding="utf-8").read())
        lua(c, "return B.god_on()")
    if target == "next":
        return 0 if step() else 1
    if target.startswith("go:"):          # straight to a chapter from here (the hub's side chapters)
        to = target[3:]
        ch, _, _ = current()
        # the chapter the game last really went into beats the loaded flows' names: Chapter2_7 loads the village's
        # c02_1_ flows mid-way, and asking from the wrong chapter crashed a game (2026-11-27 18:02)
        ok, t = lua("A", "return tostring(coop8_entered_chapter)")
        if ok and t.strip().startswith("Chapter"):
            ch = t.strip()
        if ch == to:
            print(f"already in {to}"); return 0
        # never while a game event runs (2026-11-28 00:01: asked mid player event c21e400_01 -> copy A crashed 8 ms
        # later in the sound engine); the mod's own chapter follow already waits for this
        ok, t = lua("A", "return tostring(coop8_event_running(os.clock()))")
        if ok and t.strip() == "true":
            print("a game event is running in A: not asking for a chapter change now"); return 1
        ok, t = lua("A", f'local c=B.find_all("app.ChapterFolderController")[1] c:call("requestChangeChapter_InGame","{ch}","{to}") return "asked"')
        print(f"{ch} -> {to}: {t.strip()}")
        for _ in range(60):
            time.sleep(1)
            if current("A")[0] == to and current("B")[0] == to:
                print(f"both games in {to}"); return 0
        print(f"A in {current('A')[0]}, B in {current('B')[0]}; jump A: {jump_state('A')}, B: {jump_state('B')}"); return 1
    for _ in range(20):
        ch, _, _ = current()
        if ch and rank(ch) >= rank(target):
            print(f"at {ch}"); return 0
        if not step():
            return 1
    return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))
