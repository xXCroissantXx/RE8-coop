"""pk.py (dev only): python -I pk.py : what the launcher's two copies say about themselves"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); os.environ["COOP8_PACK"] = "1"
import v8bots
for c in "AB":
    d = os.path.dirname(os.path.dirname(v8bots.data_dir(c)))
    print(c, open(os.path.join(v8bots.data_dir(c), "coop8_split_status.txt")).read().split(), v8bots.lua(c, """local s = coop8_session() local function p(f, ...) local ok, r = pcall(f, ...) return tostring(ok and r) end
return s.state .. ' ' .. s.type .. ' ' .. #s.members_list .. ' lobby ' .. p(coop8_gamemenu_lobby_shown) .. ' play ' .. p(coop8_in_play) .. ' chapter ' .. p(coop8_current_chapter) .. ' saves ' .. p(coop8_split.gate) .. ' passed ' .. coop8_split.passed .. ' refused ' .. coop8_split.refused
 .. ' keyboard ' .. p(coop8_split_keys) .. ' pads ' .. p(coop8_split_pad_word, (coop8_split.pads or { has = {} }).has)"""))
    err = [l[12:200] for l in open(os.path.join(d, "re2_framework_log.txt"), encoding="utf-8", errors="replace") if "[coop8_" in l and "error" in l.lower()]
    print("  script errors:", len(err), err[:3])
