"""t_newgame_esc.py (dev test, plan Task 7 RF4 with the real key): the session host picks "Start: New Game", the game's
difficulty choice opens, the REAL Esc (bot window only, owner idle) backs out: the game's main menu list again (the
Co-op line there) and nothing was sent. Bot B at the main menu, a hosting session through coop8_session_fake.

    python -I t_newgame_esc.py
"""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402
import botkeys  # noqa: E402

OPEN = '''
coop8_session_fake = { state = "hosting", type = "invite", lobby = "109775241000000001", owner = "1", owner_name = "Me",
    peer = "-", members = 1, error = "-" }
coop8_lobby_data.sent_start_t = nil
local page = coop8_lobby_root_page()
coop8_gamemenu_open("main", page)
for _, l in ipairs(page.lines or {}) do if l.label == "Start: New Game" then l.run(os.clock()) return "new game chosen" end end
return "no Start: New Game line"
'''
STATE = '''
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local m = sc:call("findGameObject(System.String)", "GUIMainMenu"):call("getComponent(System.Type)", sdk.typeof("app.GUIMainMenu"))
local sl = m:call("get_scrollList")
local items = sl:call("get_Items"):get_elements()
local c = items[7] and items[7]:call("get_Child")
while c and c:call("get_Name") ~= "m_name" do c = c:call("get_Next") end
return string.format("rows=%s row7=%s sent=%s", tostring(sl:call("get_ItemCount")), tostring(c and c:call("get_Message")),
    tostring(coop8_lobby_data.sent_start_t ~= nil))
'''


def main():
    print(v8bots.lua("B", OPEN, 15), flush=True)
    time.sleep(2)
    v8bots.lua("B", 'return 1', 5)
    os.system(f'"{sys.executable}" -I winshot.py B ../shots/b_newgame.png 0.5')
    botkeys.send("B", "esc", [])
    time.sleep(2)
    os.system(f'"{sys.executable}" -I winshot.py B ../shots/b_newgame_esc.png 0.5')
    ok, st = v8bots.lua("B", STATE, 15)
    st = str(st)
    good = "rows=7" in st and "row7=Co-op" in st and "sent=false" in st
    print(("PASS" if good else "FAIL") + " real Esc out of the difficulty choice: " + st)
    v8bots.lua("B", "coop8_session_fake = nil return 1", 5)
    return 0 if good else 1


if __name__ == "__main__":
    sys.exit(main())
