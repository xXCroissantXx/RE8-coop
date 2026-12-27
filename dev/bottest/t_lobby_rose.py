"""t_lobby_rose.py (dev test, 2026-12-26): an ordinary copy at the main menu, a session faked, the co-op lobby and its hall up; then her story started from
there: python -I t_lobby_rose.py A"""
import sys, time, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import v8bots, ch10_start as c
x = sys.argv[1]; lua = lambda s: v8bots.lua(x, s)[1]
print(lua('coop8_session_fake = { state = "hosting", type = "public", lobby = "109775241000000001", owner = "1", owner_name = "Bot A", peer = "2", members = 2, chapter = "-", error = "-" } return "fake"'))
time.sleep(2); print("opened", lua("return tostring(coop8_gamemenu_open('main', coop8_lobby_root_page()))"))
import t_lobbyscene_start as ls
print("hall", ls.hall_up(x), lua("return tostring(coop8_lobbyscene_state().chapters_ours)")); time.sleep(2)
c.start(x, "Chapter10_0"); time.sleep(3); w = lua(c.WHERE)
ok = " Chapter10_0 " in w and "pl3000" in w
print("PASS" if ok else "FAIL", "started from the lobby, she is in her own first chapter:", w); sys.exit(not ok)
