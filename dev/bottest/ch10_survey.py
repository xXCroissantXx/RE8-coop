"""ch10_survey.py (dev only): copy A at the start of each chapter of Shadows of Rose: its story flows, enemies' spawn points, doors,
props, our player. -> results/ch10_survey.txt"""
import subprocess, sys, time
from os.path import abspath, dirname
sys.path.insert(0, dirname(abspath(__file__)))
import ch10_start as cs
from hwlib import lua
CH = ["Chapter10_" + x for x in "0 1 2_1 2_2 2_3 2_4 2_5 3 4 5 6 10 11 12 13".split()]
Q = r"""
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local function all(t) local a = scene:call("findComponents(System.Type)", sdk.typeof(t)) return a and coop8_elements(a) or {} end
local out = {}
local fl = {} for k, v in pairs(coop8_story_flows() or {}) do fl[#fl + 1] = k .. "=" .. v end table.sort(fl)
out[1] = "  flows: " .. table.concat(fl, " ")
local f = all("app.ChapterFolderController")[1]
local act = {} for _, c in ipairs({ ACT }) do if f and f:call("checkActive", c) == true then act[#act + 1] = c end end
out[2] = "  active: " .. table.concat(act, " ") .. "  mod says " .. tostring(coop8_current_chapter())
local en = {} for _, i in ipairs(all("app.Spawn.EnemySpawnInfo")) do local ok, s = pcall(function() local g = i:call("get_GameObject") local p = g:call("get_Transform"):call("get_Position") return g:call("get_Folder"):call("get_Name") .. "/" .. g:call("get_Name") .. (i:call("get_spawnInstance") and "*" or "") .. string.format("@%.0f,%.0f,%.0f", p.x, p.y, p.z) end) if ok then en[#en + 1] = s end end table.sort(en)
out[3] = "  enemies " .. #en .. ": " .. table.concat(en, " "):sub(1, 9000)
local types = {}
for _, t in ipairs({ "app.DoorBehavior", "app.InteractItemGet", "app.PropsBehaviorTreeSave", "app.PropsBreakItemBoxParam", "app.InteractHold", "app.InteractNormal", "app.InteractEventAction", "app.LevelFlowController" }) do types[#types + 1] = t:gsub("app%.", "") .. "=" .. #all(t) end
out[4] = "  " .. table.concat(types, " ")
local p = sdk.get_managed_singleton("app.PropsManager"):get_field("<Player>k__BackingField") local t = p:call("get_Transform"):call("get_Position")
out[5] = string.format("  %s %.2f %.2f %.2f event %s", p:call("get_Name"), t.x, t.y, t.z, tostring(coop8_event_running(os.clock())))
return table.concat(out, "\n")
""".replace("ACT", ",".join('"%s"' % c for c in CH))
if __name__ == "__main__":
    want = sys.argv[1:] or CH
    for c in want:
        w = cs.start("A", c)
        if not w:
            subprocess.run([sys.executable, "-I", "start_pair.py", "--down"], capture_output=True)
            subprocess.run([sys.executable, "-I", "title_only.py", "A"], capture_output=True)
        time.sleep(7)
        print(c, "\n" + lua("A", Q) if w else "NOT STARTED", flush=True)
