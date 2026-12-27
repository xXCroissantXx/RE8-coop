"""kit_runs_test.py: whose Lei goes into which save (coop8_kit.lua with coop8_coopsave.lua), without the game.
The two real scripts run in a Lua here, against a made-up inventory, save table and disk.
   python dev/kit_runs_test.py      (needs the lupa package)"""
import os, sys
from lupa.lua54 import LuaRuntime
AUTORUN = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "reframework", "autorun")

FAKE = r"""
NOW, FILES, STAMPS, MONEY, PLAYER = 100, {}, {}, 0, 1
os.clock = function() return NOW end
log = { info = function() end }
re = { on_frame = function(f) FRAMES = FRAMES or {} FRAMES[#FRAMES + 1] = f end }
fs = { read = function(f) return FILES[f] end, write = function(f, t) FILES[f] = t end,
    glob = function() local o = {} for f in pairs(FILES) do o[#o + 1] = "x\\" .. f end return o end }
local none = { get_Count = 0 }
local items = { call = function(_, m) return 0 end }
local inv = { call = function(_, m, v)
    if m == "getMoney" then return MONEY elseif m == "setMoney" then MONEY = v elseif m == "get_items" then return items end end }
local im = { call = function(_, m) if m == "get_activeInventory" then return inv end end }
local pm = { get_field = function() return { get_address = function() return PLAYER end } end }
local td = { get_methods = function() return {} end, get_method = function() return nil end, get_field = function() return nil end }
sdk = { hook = function() end, find_type_definition = function() return td end,
    get_managed_singleton = function(n) return ({ ["app.InventoryManager"] = im, ["app.PropsManager"] = pm })[n] end }
coop8_own_new_game = function() return true end
"""
PLAY = r"""
coop8_coopsave_stamps = function() local t = {} for k, v in pairs(STAMPS) do t[k] = v end return t end
function play(s)                 -- s seconds of the game
    for _ = 1, s * 2 do NOW = NOW + 0.5 coop8_bag_jobs.kit() for _, f in ipairs(FRAMES or {}) do f() end end
end
SAVED, STAMP = {}, 1000
function save(slot, off)         -- off: the mod isn't running
    if not off then assert(coop8_coopsave_may_write(slot)) end
    STAMP = STAMP + 1 STAMPS[slot], SAVED[slot] = STAMP, MONEY
    if not off then play(3) end
end
function new_game() coop8_kit_on_jump("new") PLAYER, MONEY = PLAYER + 1, 0 play(5) end
function load_slot(slot, really)  -- as the game does: the jump, the save about to be applied, a new player. really: what -1 turned out to be
    coop8_kit_on_jump("load")
    if coop8_kit_on_slot then coop8_kit_on_slot(slot) end
    PLAYER, MONEY = PLAYER + 1, SAVED[really or slot] play(6)
    return MONEY
end
function earn(n) MONEY = n play(3) end
"""
bad = 0
def check(what, got, want):
    global bad
    bad += got != want
    print("ok  " if got == want else "BAD ", what + ":", got, "" if got == want else "(wanted %s)" % want)

def game():
    lua = LuaRuntime(unpack_returned_tuples=True)
    lua.execute(FAKE)
    boot(lua)
    return lua
def boot(lua):                                    # the scripts, as at a start of the game
    lua.execute("coop8_kit, coop8_coopsave, coop8_bag_jobs, FRAMES = nil, nil, nil, nil")
    for f in ("coop8_coopsave.lua", "coop8_kit.lua"):
        lua.execute(open(os.path.join(AUTORUN, f), encoding="utf-8-sig").read())
    lua.execute(PLAY.replace("SAVED, STAMP = {}, 1000", "SAVED, STAMP = SAVED or {}, STAMP or 1000"))

L = game(); g = L.globals()                       # the bug
g.new_game(); g.earn(5000); g.save(1)
g.new_game(); g.earn(100); g.save(2)
check("a New Game, then the older playthrough's save", g.load_slot(1), 5000)
check("  and back to the new one", g.load_slot(2), 100)
g.earn(150)
check("earned since the save, the same playthrough: kept", g.load_slot(2), 150)
check("  the other one's is still its own", g.load_slot(1), 5000)
g.earn(5200); boot(L); g = L.globals()
check("after a restart of the game: the older one, kept", g.load_slot(1), 5200)
check("  the new one", g.load_slot(2), 150)
g.save(1)
check("saved over the older one's slot: this playthrough's now", g.load_slot(1), 150)
g.earn(170); g.MONEY = 999; g.save(1, True)
check("a slot saved with the mod off: its own", g.load_slot(1), 999)
check("Continue, the game's pick not known, two playthroughs: its own", (g.earn(1234), g.load_slot(-1, 2))[1], 100)

L = game(); g = L.globals()                       # an update from v0.7.0: saves and one record, nobody knows whose
L.execute("FILES['coop8_kit.txt'] = 'kit 1\\ninv 0 money 100\\n' SAVED = { [1] = 5000 } STAMPS = { [1] = 7 }")
boot(L); g = L.globals()
check("a save from before this version: its own", g.load_slot(1), 5000)
g.earn(5100)
check("  known from then on", g.load_slot(1), 5100)
check("  and by Continue, the only playthrough there", g.load_slot(-1, 1), 5100)

L = game(); g = L.globals()                       # a New Game left at once (or Shadows of Rose), before its record starts
g.new_game(); g.earn(400); g.save(1); g.earn(450)
g.coop8_kit_on_jump("new")
check("a New Game left at once, then the older save: its record is still there", g.load_slot(1), 450)

L = game(); g = L.globals()                       # a co-op save's record isn't touched by any of it
g.new_game(); g.earn(300); g.save(1)
L.execute("FILES['coop8_kit_slot5.txt'] = 'kit 1\\ninv 0 money 777\\n' STAMPS[5] = 5 SAVED[5] = 700 "
          "coop8_coopsave.list[5] = { host = 'h', stamp = 5, chapter = 'Chapter2_1', step = 1 }")
L.execute("coop8_coopsave_enter('h', 5, true)")
check("a co-op save: its own record", g.load_slot(5), 777)
L.execute("coop8_coopsave_leave('test')")
check("  and our own game after it", g.load_slot(1), 300)
print("FAIL %d" % bad if bad else "PASS")
sys.exit(1 if bad else 0)
