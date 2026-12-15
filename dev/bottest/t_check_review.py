"""t_check_review.py (dev test, bot B in play in the slot-3 village, linked): the world check's answers to the final
review (2026-12-07). Each case feeds the check's own message handler in B and reads what it would send (CK.outq,
cleared after each case: nothing reaches A) or what it decides:

  R1  a loaded item its driver doesn't share, asked by a friend that has it stored ("wfix <key> s"): wskip, no record
  R2  a stored prop record (no driver to ask here) asked by a friend that has it stored: "wlater", no record
  R3  a loaded prop the gimmicks driver doesn't claim (nil): no plain record ("wlater", "wskip" or one marked ~ask=1)
  R4  a whole live crate: the gimmicks driver sends no "crate" line
  R5  a pooled component whose cached address now belongs to another key: find_comp re-checks the key
  R6  the winner busy (an event running): "wlater", no answer; not busy: the answer is wrapped "wapply <key> <line>"
  R7  "wapply": the loser checks its guards again before the line reaches the drivers
  R8  a guest's records from before the join: snapshot at the first census as guest, "~pre=1" on their wrecs, and the
      guest takes the host's value for such a record
  R9  the host keeps its value for a record the guest sent with "~pre=1"
  R10 a joiner (and an unlinked game) takes no census and answers no w* line
  R11 the exchange handlers' cost: a wsum with every bucket different, a find with a stale marker index (< 5 ms each)
  R12 a stored record's Boolean from a failed read ("?") is not written
  R15 a guest's record that changed after the snapshot is no longer "from before the join", even back at its value
  R13 a record marked ~ask=1 (the winner couldn't ask its driver) for a prop our own driver doesn't share: not set

    python -I t_check_review.py [R1 R2 ...]
"""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from t_snap_split import lua, linked  # noqa: E402

PRE = r"""
local CK = coop8_check
local function handle(text) for _, h in ipairs(coop8_event_handlers) do pcall(h, text) end end
local function q(prefix) for _, t in ipairs(CK.outq or {}) do if t:sub(1, #prefix) == prefix then return t end end return nil end
local function me()
    local pm = sdk.get_managed_singleton("app.PropsManager")
    local go = pm and pm:get_field("<Player>k__BackingField")
    return go and go:call("get_Transform"):call("get_Position")
end
local function far(c, m)
    local ok, p = pcall(function() return c:call("get_GameObject"):call("get_Transform"):call("get_Position") end)
    local P = me()
    return ok and p and P and ((p.x - P.x) ^ 2 + (p.z - P.z) ^ 2) > (m or 8) ^ 2
end
local function loaded_of(kind, test)
    for key, e in pairs(CK.census) do
        if e.kind == kind and not e.stored then
            local c = coop8_check_find(key)
            if c and test(key, e, c) then return key, e, c end
        end
    end
end
local saved = { role = coop8_join_role, host = coop8_enemies_is_host, ev = coop8_event_running, story = CK.story_same }
local function restore()
    coop8_join_role, coop8_enemies_is_host, coop8_event_running, CK.story_same = saved.role, saved.host, saved.ev, saved.story
    CK.outq = {}
end
local ok, r = pcall(function()
BODY
end)
restore()
return ok and tostring(r) or ("FAIL error " .. tostring(r))
"""

IS = "app.Spawn.SaveDataSection_ItemSpawnInfo"
PC = "app.SaveDataSection_PropsConfigure"
CASES = {
    "R1": r"""
local key = loaded_of("IS", function(k, e, c) return coop8_items_event_for(c) == false and far(c) end)
if not key then return "SKIP no loaded far item its driver keeps" end
CK.outq = {}
handle("wfix " .. key .. " s")
if q("wrec " .. key) then return "FAIL the record was sent (" .. q("wrec " .. key):sub(1, 80) .. ")" end
if not q("wskip " .. key) then return "FAIL no wskip" end
return "ok"
""",
    "R2": r"""
local key
for k, e in pairs(CK.census) do if e.kind == "PC" and e.stored then key = k break end end
if not key then return "SKIP no stored prop record" end
CK.outq = {}
handle("wfix " .. key .. " s")
if q("wrec " .. key) then return "FAIL the record was sent" end
if not q("wlater " .. key) then return "FAIL no wlater" end
return "ok"
""",
    "R3": r"""
local key
for _, kind in ipairs({ "PC", "app.SaveDataSection_PropsBehaviorTree" }) do
    key = key or loaded_of(kind, function(k, e, c) return coop8_gimmicks_event_for(c) == nil and far(c) end)
end
if not key then return "SKIP no loaded far prop the driver doesn't claim" end
CK.outq = {}
handle("wfix " .. key)
local w = q("wrec " .. key)
if w and not w:find("~ask=1", 1, true) then return "FAIL the record was sent for a prop no driver claims" end
return "ok"
""",
    "R4": r"""
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local arr = scene:call("findComponents(System.Type)", sdk.typeof("app.PropsBreakItemBoxParam"))
for _, b in ipairs(arr and arr:get_elements() or {}) do
    local go = b:call("get_GameObject")
    local bt = go and go:call("getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))
    local node = bt and bt:call("getCurrentNodeName", 0)
    local pc = go and go:call("getComponent(System.Type)", sdk.typeof("app.PropsConfigure"))
    if go and go:call("get_UpdateSelf") == true and pc and node and node ~= "Broken" and not go:call("get_Name"):find("Tutorial") then
        local p = go:call("get_Transform"):call("get_Position")
        if math.abs(p.x) + math.abs(p.y) + math.abs(p.z) > 0.01 then
            local a = coop8_gimmicks_event_for(pc)
            if type(a) == "string" then return "FAIL a whole crate (" .. node .. ") answers " .. a end
            return "ok (" .. tostring(a) .. ")"
        end
    end
end
return "SKIP no whole live crate"
""",
    "R5": r"""
local K2 = "eeeeeeee00000000000000000000eeee"
local key, e, c
for k, x in pairs(CK.census) do
    if x.ti and not x.stored then
        local cc = coop8_check_find(k)
        if cc then key, e, c = k, x, cc break end
    end
end
if not key then return "SKIP no loaded unlisted record" end
local a = c:get_address() .. ":" .. c:call("get_GameObject"):get_address()
CK.census[K2] = { kind = e.kind, ti = e.ti, state = "", hash = 0 }
CK.addr_t = os.clock()
CK.addr_key[a] = K2
local got = coop8_check_find(K2)
CK.census[K2] = nil
CK.addr_key = {}
if got then return "FAIL found " .. key:sub(1, 8) .. "'s component for another key" end
return "ok"
""",
    "R6": r"""
local key = loaded_of("app.SaveDataSection_Door", function(k, e, c) return type(coop8_world_event_for(c)) == "string" and far(c) end)
if not key then return "SKIP no loaded far door with a line" end
coop8_event_running = function() return true end
CK.outq = {}
handle("wfix " .. key)
local busy_ans = q("wapply " .. key) or q("wrec " .. key)
local busy_later = q("wlater " .. key)
coop8_event_running = saved.ev
local t1 = os.clock()
while os.clock() - t1 < 0.003 do end              -- (the situation is read once per clock tick)
CK.outq = {}
handle("wfix " .. key)
local free_ans = q("wapply " .. key)
if busy_ans then return "FAIL answered while busy: " .. busy_ans:sub(1, 60) end
if not busy_later then return "FAIL no wlater while busy" end
if not free_ans then return "FAIL the answer isn't wrapped (wapply)" end
return "ok"
""",
    "R7": r"""
local K3 = "dddddddd00000000000000000000dddd"
local got = {}
local rec = function(t) if t:sub(1, 7) == "zzztest" then got[#got + 1] = t end end
coop8_event_handlers[#coop8_event_handlers + 1] = rec
local function unrec() for i = #coop8_event_handlers, 1, -1 do if coop8_event_handlers[i] == rec then table.remove(coop8_event_handlers, i) end end end
local res = (function()
    CK.diff[K3] = { kind = "app.SaveDataSection_Door", seen_t = os.clock() - 100, fields = { InnerLock = { "1", "0" } }, wfix_t = os.clock(), tries = { os.clock() } }
    CK.story_same = false
    handle("wapply " .. K3 .. " zzztest 1")
    if #got > 0 then return "FAIL applied with the story different" end
    if not CK.diff[K3] or CK.diff[K3].wait ~= "story" then return "FAIL no wait story (" .. tostring(CK.diff[K3] and CK.diff[K3].wait) .. ")" end
    CK.story_same = true
    CK.diff[K3].wfix_t, CK.diff[K3].wait = os.clock(), nil
    handle("wapply " .. K3 .. " zzztest 2")
    if #got ~= 1 or got[1] ~= "zzztest 2" then return "FAIL not applied with the guards clear (" .. #got .. ")" end
    return "ok"
end)()
unrec()
CK.diff[K3] = nil
return res
""",
    "R8": r"""
local K4 = "cccccccc00000000000000000000cccc"
coop8_join_role = function() return "guest" end
coop8_enemies_is_host = function() return false end
CK.pre = nil
coop8_check_on_census(os.clock(), CK.census)
if type(CK.pre) ~= "table" or next(CK.pre) == nil then CK.pre = nil return "FAIL no snapshot at the first census as guest" end
local key = next(CK.census)
CK.sent_wrec = {}
CK.outq = {}
handle("wkeys " .. ((tonumber(key:sub(1, 2), 16) or 0) % 64))
local w = q("wrec " .. key)
local res = "ok"
if not (w and w:find("~pre=1", 1, true)) then res = "FAIL wrec without ~pre=1: " .. tostring(w):sub(1, 80) end
CK.census[K4] = { kind = "PC", state = "Broken=1;", hash = coop8_check_hash("Broken=1;") }
CK.pre[K4] = CK.census[K4].hash
handle("wrec " .. K4 .. " PC Broken=0")
local dcs = coop8_check_decide(K4, "Broken")
CK.census[K4], CK.diff[K4], CK.pre = nil, nil, nil
CK.sent_wrec = {}
if res ~= "ok" then return res end
if dcs == "wait friend" or dcs == "report" or dcs == nil then return "FAIL a pre-join record kept the guest's value (" .. tostring(dcs) .. ")" end
return "ok"
""",
    "R9": r"""
local K5 = "bbbbbbbb00000000000000000000bbbb"
coop8_join_role = function() return "host" end
coop8_enemies_is_host = function() return true end
CK.baseline = false
CK.census[K5] = { kind = "PC", state = "Broken=0;", hash = coop8_check_hash("Broken=0;") }
handle("wrec " .. K5 .. " PC Broken=1 ~pre=1")
local dcs = coop8_check_decide(K5, "Broken")
CK.census[K5], CK.diff[K5] = nil, nil
if dcs ~= "wait friend" then return "FAIL the host takes a guest's pre-join value (" .. tostring(dcs) .. ")" end
return "ok"
""",
    "R13": r"""
local key, e, c = loaded_of("PC", function(k, e, c) return coop8_gimmicks_event_for(c, true) ~= true and far(c) end)
if not key then return "SKIP no loaded far prop our driver doesn't share" end
local p = c:call("get_GameObject"):call("get_Transform"):call("get_Position")
local wold = CK.where[key]
CK.where[key] = { pos = { p.x, p.y, p.z } }
local calls = 0
local fp = coop8_check_fix_props
coop8_check_fix_props = function() calls = calls + 1 return true end
local function try(extra)
    CK.diff[key] = { kind = e.kind, seen_t = os.clock() - 100, fields = { Broken = { "0", "1" } }, wfix_t = os.clock(), tries = { os.clock() }, wins = { Broken = "1" } }
    calls = 0
    handle("wrec " .. key .. " PC Broken=1 ~fix=1" .. extra)
    local w = CK.diff[key] and CK.diff[key].wait
    CK.diff[key] = nil
    return calls, w
end
local plain, why = try("")
local asked = try(" ~ask=1")
coop8_check_fix_props = fp
CK.where[key] = wold
if plain == 0 then return "SKIP the guards hold the fix here (" .. tostring(why) .. ")" end
if asked > 0 then return "FAIL set a prop our driver doesn't share" end
return "ok"
""",
    "R15": r"""
local K6 = "aaaaaaaa00000000000000000000aaaa"
coop8_join_role = function() return "guest" end
CK.census[K6] = { kind = "PC", state = "Broken=1;", hash = 2 }
CK.pre = { [K6] = 1 }
coop8_check_on_census(os.clock(), CK.census)
local still = CK.pre and CK.pre[K6]
CK.census[K6], CK.pre = nil, nil
if still then return "FAIL a changed record is still from before the join" end
return "ok"
""",
    "R11": r"""
local t = {}
for b = 0, 63 do t[#t + 1] = b .. ":1" end
CK.sent_wkeys = {}
CK.outq = {}
local t0 = os.clock()
handle("wsum " .. table.concat(t, " ") .. " s:1")
local ms1 = (os.clock() - t0) * 1000
CK.sent_wkeys = {}
local key
for k, e in pairs(CK.census) do if e.mi and e.mi > 3 and not e.stored then key = k break end end
local ms2 = 0
if key then
    local mi = CK.census[key].mi
    CK.census[key].mi = 0
    t0 = os.clock()
    coop8_check_find(key)
    ms2 = (os.clock() - t0) * 1000
    CK.census[key].mi = mi
end
if ms1 > 5 or ms2 > 5 then return string.format("FAIL wsum %.1f ms, stale find %.1f ms", ms1, ms2) end
return string.format("ok (wsum %.1f ms, stale find %.1f ms)", ms1, ms2)
""",
    "R12": r"""
local h = sdk.find_type_definition("app.GlobalService"):get_method("get_sSaveMarkerHolder"):call(nil)
local rs = h:get_field("SaveRoomDataList")
for i = 0, rs:call("get_Count") - 1 do
    local r = rs:call("get_Item", i)
    if r and r:get_type_definition():get_full_name() == "app.SaveDataSection_Door" then
        local was = r:get_field("InnerLock")
        local wrote = coop8_check_write_stored(r, { InnerLock = "?" })
        r:set_field("InnerLock", was)
        if wrote then return "FAIL a failed read (?) was written" end
        return "ok"
    end
end
return "SKIP no stored door"
""",
}

R10_SET = r"""
CK_T_ROLE = CK_T_ROLE or coop8_join_role
coop8_join_role = function() return "joiner" end
coop8_check.walk, coop8_check.census_t = nil, -1e9
coop8_check.outq = {}
for _, h in ipairs(coop8_event_handlers) do pcall(h, "wsum 0:1 1:1 s:1") end
local w = false
for _, t in ipairs(coop8_check.outq) do if t:sub(1, 5) == "wkeys" then w = true end end
coop8_check.outq = {}
return tostring(w)
"""
R10_GET = r"""
local res = tostring(coop8_check.walk ~= nil or coop8_check.census_t > 0)
coop8_join_role = CK_T_ROLE
CK_T_ROLE = nil
return res
"""


def case(name):
    if name == "R10":
        try:
            answered = lua("B", R10_SET)
            time.sleep(1.5)
            census = lua("B", R10_GET)
        finally:
            lua("B", "if CK_T_ROLE then coop8_join_role = CK_T_ROLE CK_T_ROLE = nil end return 1")
        if answered != "false":
            return "FAIL a joiner answered a wsum (%s)" % answered
        if census != "false":
            return "FAIL a joiner started a census (%s)" % census
        return "ok"
    body = CASES[name].replace('"IS"', '"%s"' % IS).replace('"PC"', '"%s"' % PC).replace(" PC ", " %s " % PC)
    return lua("B", PRE.replace("BODY", body), 30)


def main():
    if not linked("B"):
        print("SKIP B doesn't see its friend: start both and link them first")
        return 2
    names = sys.argv[1:] or sorted(list(CASES) + ["R10"], key=lambda s: int(s[1:]))
    bad = 0
    for n in names:
        r = case(n)
        print(n, r)
        if r.startswith("FAIL"):
            bad += 1
    print("TCR %s %d of %d" % ("FAIL" if bad else "PASS", len(names) - bad, len(names)))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
