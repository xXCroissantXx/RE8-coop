"""t_place_live.py [png] (bot A at the main menu): the lobby's chapter picture shows, and no player's name lies under it, with 1 to 4 players."""
import sys, time, subprocess
sys.path.insert(0, ".")
import v8bots
def lua(s): return str(v8bots.lua("A", s, 10)[1]).strip()
PEOPLE = [("9", "Alex", "ethan"), ("8", "Sam", "chris"), ("7", "Jordan", "mia"), ("6", "Riley with a long name", "rose")]
bad, n = [], 0
own = lua("T_PLACE = coop8_lobby_place_own return 1")
try:
    for count in (1, 2, 3, 4):
        rows = ", ".join("{ id = '%s', name = '%s', look = '%s', view = 'tps', ready = true, host = %s, me = %s }" % (i, a, k, str(i == "9").lower(), str(i == "9").lower()) for i, a, k in PEOPLE[:count])
        lua("""local l = { %s } coop8_session_fake = { state = 'hosting', type = 'friends', code = '-', lobby = '5', owner = '9', owner_name = 'Alex', peer = '-', members = %d, max = 4, error = '-',
            chapter = '-', game = 'story', place = '-', members_list = l } coop8_stage_fake_members = coop8_stage_wanted({ state = 'hosting', members_list = l }, true)
            coop8_lobby_place_own = function() return '017 Chapter2_6' end return 1""" % (rows, count))
        t0, tags = time.time(), 0
        while time.time() - t0 < 14 and tags != count:
            time.sleep(0.7)
            tags = int(lua("return #coop8_lobbyui_state().tags") or 0)
        time.sleep(1.0)
        # a name: 520 wide at most, but no wider than its letters (28 high: about 13 each); 63 above its place to its foot
        out = lua("""local s = coop8_lobbyui_state() if not s.pic then return 'no picture' end local p, hit = s.pic, {}
            for _, t in ipairs(s.tags) do local h = #t.name * 13 / 2 + 6
                if t.x + h > p.x and t.x - h < p.x + p.w and t.y > p.y and t.y - 63 < p.y + p.h then hit[#hit + 1] = t.name end end
            return #s.tags .. ' names, ' .. (#hit == 0 and 'clear' or 'under the picture: ' .. table.concat(hit, ', '))""")
        n += 1
        if out != f"{count} names, clear": bad.append(f"{count} players: {out}")
    if len(sys.argv) > 1: subprocess.run([sys.executable, "-I", "winshot.py", "A", sys.argv[1], "1.0"], capture_output=True)
finally:
    lua("coop8_session_fake, coop8_stage_fake_members = nil, nil coop8_lobby_place_own = T_PLACE return 1")
print(f"{'FAIL' if bad else 'PASS'} {n - len(bad)}/{n}" + (": " + "; ".join(bad) if bad else ""))
