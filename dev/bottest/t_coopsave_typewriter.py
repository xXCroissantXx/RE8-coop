"""t_coopsave_typewriter.py (dev test, B in play from slot 3, no friend needed): a typewriter in the host's world.
    python -I t_coopsave_typewriter.py
NOTHING IS WRITTEN: the bots' save guard and sv_probe.lua's block are both on. No confirm is pressed: the open screen's answer is
put in by sv_flowtrace.lua, as if that slot had been picked. The host's world is made up (coop8_coopsave_enter); the slots'
stamps are stood in for where a case needs it."""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hwlib import *  # noqa: F401,F403
SEEN = "local t = table.concat(SV.seen, ' | ') SV.seen = {} return t"
before = saves()
print(lua("B", snip("sv_probe.lua"))[:30], lua("B", snip("sv_flowtrace.lua")), lua("B", snip("sv_cancel.lua")))
lua("B", "SF.off = true CS_SAY, CS_STAMPS, CS_SAID = coop8_join_say, coop8_coopsave_stamps, {} "
         "coop8_join_say = function(t) CS_SAID[#CS_SAID + 1] = t end coop8_hostworld.host = 'Bob' return 1")
OPEN = "local m = sdk.get_managed_singleton('app.SaveLoadFlowManager') return tostring(m:call('get_isExecute'))"
WALKS = "return tostring(sdk.get_managed_singleton('app.SaveLoadFlowManager'):get_field('FlowObject') == nil and coop8_in_play())"
DRAWN = """local sc = sdk.call_native_func(sdk.get_native_singleton('via.SceneManager'), sdk.find_type_definition('via.SceneManager'), 'get_CurrentScene')
local a = sc:call('findComponents(System.Type)', sdk.typeof('app.GUISaveLoad')) local n = 0
for _, c in ipairs(a and a:get_elements() or {}) do if c:call('get_GameObject'):call('get_DrawSelf') then n = n + 1 end end return tostring(n)"""


def world(listed="{}", stamps="CS_STAMPS"):
    lua("B", f"coop8_coopsave.list = {listed} coop8_coopsave_stamps = {stamps} coop8_coopsave_enter('h1', nil, false) "
             "CS_SAID, SV.seen, SF.seen = {}, {}, {} return 1")


def pick(name, slot):
    """opens the typewriter and picks the slot -> (what reached the last step before the disk, what was said)"""
    lua("B", f"SF.choose, SF.done, SF.off = {slot}, nil, true return 1")
    # (in the host's world, as far as the typewriter can tell: the rest of that state would start its own work)
    print(name + ":", lua("B", "local w = coop8_coopsave.coop coop8_hostworld.borrowed = w local r = (function() " + snip("sv_open.lua") + " end)() coop8_hostworld.borrowed = false return r"))
    check(name + ": the save screen opens", until("B", OPEN, 4) and until("B", DRAWN, 6, "1"))
    time.sleep(1.5)
    lua("B", "SF.off, CANCEL_GO = nil, os.clock() + 2 return 1")
    check(name + ": the flow ends", until("B", OPEN, 12, "false"))
    check(name + ": the player can go on", until("B", WALKS, 5))
    check(name + ": the screen is gone", until("B", DRAWN, 5, "0"))
    time.sleep(1)
    lua("B", "SF.off = true return 1")
    return lua("B", SEEN), lua("B", "return table.concat(CS_SAID, ' / ')")


try:
    world()
    got, said = pick("an own save", 3)
    check("an own save: nothing reaches the disk's door", "SaveViaStart slot=3" not in got and "type=2404115129" not in got, got)
    check("an own save: said", said == "Slot 3 is your own save. Pick an empty slot.", said)
    world()
    got, said = pick("an empty slot", 5)
    check("an empty slot: saved there", "SaveViaStart slot=5 app.SaveDataGameSlot" in got, got[:200])
    check("an empty slot: the gate let it", lua("B", "local l = coop8_coopsave.last return tostring(l and l.slot) .. ' ' .. tostring(l and l.ok)") == "5 true")
    lua("B", "coop8_coopsave.pending = nil return 1")
    world("{}", "function() local t = {} for n = 0, 20 do t[n] = 10 + n end return t end")
    got, said = pick("all 20 used", 20)
    check("all 20 used: nothing written", "type=2404115129" not in got, got)
    check("all 20 used: said", said.startswith("No empty slot left: your progress here can't be saved."), said)
    world("{ [7] = { host = 'h1', stamp = 17, chapter = 'Chapter2_2', step = 1 } }", "function() local t = {} for n = 0, 20 do t[n] = 10 + n end return t end")
    got, said = pick("all 20 used, ours is 7", 20)
    check("all 20 used, ours is 7: nothing written, said", "type=2404115129" not in got and said == "Slot 20 isn't your co-op save with this host. That's slot 7.", said + got)
    lua("B", "coop8_coopsave_leave('test') CS_SAID, SV.seen = {}, {} coop8_coopsave_stamps = CS_STAMPS return 1")
    got, said = pick("the own game, slot 3", 3)
    check("the own game: as ever", "SaveViaStart slot=3 app.SaveDataGameSlot" in got and said == "", got[:120] + said)
finally:
    lua("B", "SF.off, coop8_join_say, coop8_coopsave_stamps = true, CS_SAY, CS_STAMPS coop8_coopsave.pending = nil "
             "coop8_coopsave.list = coop8_coopsave_parse(fs.read('coop8_coopsaves.txt')) coop8_coopsave_leave('test') return 1")
check("the broken script: nothing written in the host's world", lua("B", "local f, b = coop8_coopsave_may_write, coop8_hostworld.borrowed "
      "coop8_coopsave_may_write = nil coop8_hostworld.borrowed = true local a = coop8_hostworld_may_save(0) coop8_hostworld.borrowed = false "
      "local c = coop8_hostworld_may_save(0) coop8_coopsave_may_write, coop8_hostworld.borrowed = f, b return tostring(a) .. ' ' .. tostring(c)") == "false true")
check("saves unchanged", saves() == before)
sys.exit(done("TCT"))
