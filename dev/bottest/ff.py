"""ff.py: fast-forward the story to a node (dev only): python -I ff.py <flow> <node>
Bot A sends the game's own "next" for the flow until it is on the node (chapter changes on the way are followed:
give the flow of the chapter you want to end in, e.g. c02_1_Main 1400 from the prologue). Bot B follows by the mod.
No snapshots: this is for getting to a test spot, not for checking."""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from story_run import src, lua, alive
from story_walk import busy


def flows(c):
    ok, text = lua(c, "local t=coop8_story_flows() local s={} for k,v in pairs(t) do s[#s+1]=k..'='..v end return table.concat(s,' ')", 20)
    return dict(p.split("=") for p in text.split()) if ok else None


def main(argv):
    # --alone: A only (B is down or frozen: the drop-in catch-up test); B isn't asked, loaded or waited for
    alone = "--alone" in argv
    argv = [a for a in argv if a != "--alone"]
    if alone:
        globals()["ALONE"] = True
    # several "<flow> <node>" pairs are done one after the other
    if len(argv) > 3:
        for i in range(1, len(argv) - 1, 2):
            r = main([argv[0], argv[i], argv[i + 1]] + (["--alone"] if alone else []))
            if r:
                return r
        return 0
    flow, target = argv[1], argv[2]
    alone = alone or globals().get("ALONE", False)
    for c in ("A" if alone else "AB"):
        for f in ("bot_prelude.lua", "story_lib.lua"):
            lua(c, src(f))
        lua(c, "return B.god_on()")
    t0 = time.time()
    while time.time() - t0 < 1500:
        if alive() < (1 if alone else 2):
            print("a copy is gone"); return 1
        fa, fb = flows("A"), ({} if alone else flows("B"))
        if fa is None:
            print("A doesn't answer"); return 1
        if fb is None:
            print("B doesn't answer"); return 1
        if fa.get(flow) == target:
            for _ in range(0 if alone else 30):
                fb = flows("B") or {}
                if fb.get(flow) == target:
                    break
                time.sleep(1)
            print(f"A on {flow} {target}; B on {fb.get(flow)}  ({time.time() - t0:.0f} s)")
            return 0
        if flow in fa and fa[flow].isdigit() and int(fa[flow]) > int(target):
            print(f"A is already past it: {flow} {fa[flow]}"); return 1
        mains = [n for n in fa if n.endswith("_Main")]
        cur_flow = flow if flow in fa else (mains[0] if mains else None)
        if cur_flow == flow and fa[flow] == "0" and not flow.endswith("_Main"):
            print(f"{flow} hasn't been started by the story yet"); return 1
        if cur_flow is None:
            time.sleep(2); continue
        # B first catches up, and no scene may be running, before the next push
        if (not alone and fb.get(cur_flow) != fa.get(cur_flow)) or busy("A") or (not alone and busy("B")):
            # A scene: skip it the game's own way (the friend's game follows the skip). Never push the story on in
            # the middle of a cutscene (that froze the game). A scene that can't be skipped is a state you play in
            # (carrying the baby): after 70 s of it, go on.
            if busy("A"):
                ok, r = lua("A", "return tostring(coop8_skip_scene('bot'))")
                if "true" in r:
                    print(f"{time.time() - t0:5.0f} s  skipped a scene", flush=True)
                    time.sleep(3); continue
                ok, r = lua("A", "local es = sdk.get_managed_singleton('app.EventSystemApp') return tostring(es and es:call('isNoSkipEvent()'))")
                if "true" in r and time.time() - globals().setdefault("_busy_t", time.time()) > 70:
                    globals()["_busy_t"] = time.time()
                else:
                    time.sleep(1); continue
            else:
                time.sleep(1); continue
        globals()["_busy_t"] = time.time()
        was = fa[cur_flow]
        lua("A", f'return SR.send_next("{cur_flow}")')
        print(f"{time.time() - t0:5.0f} s  {cur_flow} {was} -> ...", flush=True)
        for _ in range(12):
            time.sleep(1)
            f2 = flows("A") or {}
            if f2.get(cur_flow) != was:
                break
        time.sleep(2)
    print("gave up after 25 minutes")
    return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))
