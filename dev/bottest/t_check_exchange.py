"""t_check_exchange.py (dev test, two bots): the world check finds what differs between the two games.
In B only, two stored records (areas not loaded now) are changed with no event sent: a door record's InnerLock and a
prop record's GimmickSuccess. (A loaded record can't be changed this way: the game rebuilds it from its object at
every read.) A must list exactly those two records as new differences, with the right ours/friend values, within 30 s
(a census takes ~8 s; what already differs is taken once A's list stays the same for 10 s).
A made-up key in a "wkeys" event (a record that vanished after a load) gives no error and no difference. Then B's
records are put back and A's differences must clear. The check's traffic while nothing new differs is noted.

    python -I reload.py AB check      (first, if coop8_check.lua changed)
    python -I t_check_exchange.py
"""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from t_snap_split import lua, linked  # noqa: E402

# B: find two stored records (a door, a prop with a GimmickSuccess field), flip them, say their keys and old values
FLIP_LUA = r"""
local h = sdk.find_type_definition("app.GlobalService"):get_method("get_sSaveMarkerHolder"):call(nil)
local rs = h:get_field("SaveRoomDataList")
local door, props
for i = 0, rs:call("get_Count") - 1 do
    local r = rs:call("get_Item", i)
    local tn = r and r:get_type_definition():get_full_name()
    if not door and tn == "app.SaveDataSection_Door" then door = r end
    if not props and tn == "app.SaveDataSection_PropsConfigure" then props = r end
end
if not (door and props) then return "none" end
local dk, pk = coop8_check_key(door:get_field("SaveGuid")), coop8_check_key(props:get_field("SaveGuid"))
local dw, pw = door:get_field("InnerLock"), props:get_field("GimmickSuccess")
door:set_field("InnerLock", not dw)
props:set_field("GimmickSuccess", not pw)
return dk .. " " .. tostring(dw) .. " " .. pk .. " " .. tostring(pw)
"""

# B: put the records back (found again by key)
PUT_LUA = r"""
local h = sdk.find_type_definition("app.GlobalService"):get_method("get_sSaveMarkerHolder"):call(nil)
local rs = h:get_field("SaveRoomDataList")
local n = 0
for i = 0, rs:call("get_Count") - 1 do
    local r = rs:call("get_Item", i)
    local k = r and coop8_check_key(r:get_field("SaveGuid"))
    if k == "%s" then r:set_field("InnerLock", %s) n = n + 1 end
    if k == "%s" then r:set_field("GimmickSuccess", %s) n = n + 1 end
end
return n
"""

DIFFS_LUA = r"""
local d = coop8_check_diffs and coop8_check_diffs()
if not d then return "nodiffs" end
local t = {}
for k, e in pairs(d) do
    local f = {}
    for name, v in pairs(e.fields or {}) do f[#f + 1] = name .. "=" .. tostring(v[1]) .. "/" .. tostring(v[2]) end
    table.sort(f)
    t[#t + 1] = k .. "|" .. table.concat(f, ",")
end
table.sort(t)
return table.concat(t, " ")
"""


def diffs(c):
    r = lua(c, DIFFS_LUA)
    if r == "nodiffs" or r.startswith("ERR"):
        return None
    out = {}
    for item in r.split():
        k, _, f = item.partition("|")
        out[k] = dict(x.split("=", 1) for x in f.split(",") if "=" in x)
    return out


def bytes_out(c):
    r = lua(c, "return tostring(coop8_check and coop8_check.bytes_out or 0)")
    try:
        return float(r)
    except ValueError:
        return 0.0


def main():
    for c in "AB":
        if not linked(c):
            print("SKIP %s doesn't see its friend: start both and link them first" % c)
            return 2
    if diffs("A") is None:
        print("FAIL no exchange (coop8_check_diffs missing in A)")
        return 1
    # what already differs settles into the baseline: the same list twice, 10 s apart (90 s at most)
    before, ts = diffs("A") or {}, time.time()
    while time.time() - ts < 90:
        time.sleep(10)
        now_d = diffs("A") or {}
        if set(now_d) == set(before):
            break
        before = now_d
    b0, t0b = bytes_out("A"), time.time()
    time.sleep(20)
    kb_min = (bytes_out("A") - b0) / 1024.0 * 60.0 / (time.time() - t0b)
    print("baseline: %d differing records in A, check traffic %.1f KB/min" % (len(before), kb_min))
    r = lua("B", FLIP_LUA).split()
    if len(r) != 4:
        print("SKIP B has no stored door and prop records (%s)" % " ".join(r))
        return 2
    dk, dw, pk, pw = r
    lo = lambda v: "1" if v == "true" else "0"      # noqa: E731
    want = {dk: ("InnerLock", lo(dw), "0" if dw == "true" else "1"),
            pk: ("GimmickSuccess", lo(pw), "0" if pw == "true" else "1")}
    bad = []
    try:
        t0 = time.time()
        got, d = None, {}
        while time.time() - t0 < 30:
            time.sleep(1)
            d = diffs("A") or {}
            new = {k: v for k, v in d.items() if k not in before}
            if set(new) == set(want) and all(new[k].get(f) == "%s/%s" % (o, t) for k, (f, o, t) in want.items()):
                got = time.time() - t0
                break
        if got is None:
            new = {k: v for k, v in d.items() if k not in before}
            bad.append("A's new differences after 30 s: %s (want %s)" % (new, want))
        # a key we don't have (vanished after a load): no error, no difference
        fake = "05ffffff" + "0" * 24
        r = lua("A", 'local e = 0 for _, h in ipairs(coop8_event_handlers) do if not pcall(h, "wkeys 5 %s:123") then '
                     'e = e + 1 end end return tostring(e) .. " " .. tostring(coop8_check_diffs()["%s"] ~= nil)'
                % (fake, fake))
        if r != "0 false":
            bad.append("made-up wkeys key: errors/listed = %s (want 0 false)" % r)
    finally:
        n = lua("B", PUT_LUA % (dk, dw, pk, pw))
    if n != "2":
        bad.append("put back %s of 2 records in B" % n)
    t1, cleared = time.time(), None
    while time.time() - t1 < 30:
        time.sleep(1)
        d = diffs("A") or {}
        if dk not in d and pk not in d:
            cleared = time.time() - t1
            break
    if cleared is None:
        bad.append("A's differences didn't clear in 30 s after B's records were put back")
    if bad:
        print("TCX FAIL " + "; ".join(bad))
        return 1
    print("TCX PASS 2 diffs in %.0f s, cleared in %.0f s, %.1f KB/min of check events (baseline %d differing)"
          % (got, cleared, kb_min, len(before)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
