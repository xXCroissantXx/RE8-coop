"""t_story_box.py (dev test, bots B and A): the story's item box stays each game's own.
Village's item boxes are where the story keeps our things while it takes them away (InventoryManager.moveTo(box): the
bag's items and Lei copied into the box, the items gone from the bag a moment later). Each game does that with its own
story, so neither the kit (coop8_kit.lua) nor the key items (coop8_items.lua) may read it as a change:
  * before 2026-11-30 the kit's record followed the emptied bag (its weapons lost), and a load we chose that landed
    there would have put them back into the emptied bag;
  * the key items watcher told the friend each key item was "used up": the friend's game took them out of its bag
    (bot A lost the Maiden Crest, the Demon Crest and the Family Photo when B's bag went into its box).
Here B's own bag goes into its box with the game's moveTo (on the game's update). PASS when 6 s later B's bag has no
weapons, B's record still has every weapon it had, the kit says "away", a load we chose (coop8_kit_on_jump "load" with a
new settle) puts nothing back while the gear is in the box, and A still has every key item it had; then B loads its
save again (load_slot.py B 3: the save's own bag, its box empty), its record follows again with its weapons, and A has
the same key items (none twice).

    python -I t_story_box.py
"""
import os, subprocess, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402

COMMON = """
local im = sdk.get_managed_singleton('app.InventoryManager')
local inv = im:call('get_activeInventory')
local bm = sdk.get_managed_singleton('app.ItemBoxManager')
local box = bm:call('findItemBox(System.UInt32)', 1706832816)
local function weapons_in_bag()
    local n, items = 0, inv:call('get_items')
    for i = 0, items:call('get_Count') - 1 do
        local tn = items:call('get_Item', i):get_type_definition():get_name()
        if tn == 'WeaponGunCore' or tn == 'WeaponMeleeCore' then n = n + 1 end
    end
    return n
end
local function keys_in_bag()
    local n, items = 0, inv:call('get_items')
    for i = 0, items:call('get_Count') - 1 do
        local w = items:call('get_Item', i):call('get_work')
        if w:get_field('ItemCategoryHash') == 290592539 then n = n + 1 end
    end
    return n
end
local function rec_weapons()
    local s = coop8_kit_state()
    local sec = s.rec and s.rec[s.inv]
    local n = 0
    for _ in pairs(sec and sec.weapons or {}) do n = n + 1 end
    return n
end
"""


def lua(bot, code):
    ok, r = v8bots.lua(bot, COMMON + code, 15)
    return str(r) if ok else "ERROR " + str(r)


def main():
    pre = lua("B", "local s = coop8_kit_state() return tostring(s.applied) .. ' ' .. tostring(s.inv) .. ' ' .. rec_weapons() .. ' ' .. weapons_in_bag() .. ' ' .. box:call('get_items'):call('get_Count')").split()
    if len(pre) != 5 or pre[0] != "true" or pre[1] != "0" or pre[2] == "0" or pre[2] != pre[3] or pre[4] != "0":
        print("SKIP setup: B's kit isn't following Ethan's inventory with weapons, or its box isn't empty: %s" % " ".join(pre))
        return 0
    ka = lua("A", "return keys_in_bag()")
    if not ka.isdigit() or ka == "0":
        print("SKIP setup: A has no key items to lose (%s)" % ka)
        return 0
    n0 = pre[2]
    kb = lua("B", "return keys_in_bag()")
    print("before: B's record %s weapons, bag %s, %s key items, box empty; A holds %s key items" % (n0, pre[3], kb, ka))
    # every ikey line B sends from here on is counted (B's own sender wrapped; put back at the end)
    lua("B", "T_IKEY = 0 if not T_SEND0 then T_SEND0 = coop8_send_event end coop8_send_event = function(l) if tostring(l):find('^ikey') then T_IKEY = T_IKEY + 1 end return T_SEND0(l) end return 'counting'")
    print(lua("B", """local once = false
re.on_pre_application_entry('UpdateBehavior', function()
    if once then return end
    once = true
    T_KITBOX = tostring(pcall(im.call, im, 'moveTo', box, false))
end)
return 'moveTo asked'"""))
    time.sleep(6)
    mid = lua("B", "local s = coop8_kit_state() return tostring(T_KITBOX) .. ' ' .. weapons_in_bag() .. ' ' .. rec_weapons() .. ' ' .. tostring(s.away) .. ' ' .. box:call('get_items'):call('get_Count')").split()
    m = mid + ["?"] * 5
    ka_mid = lua("A", "return keys_in_bag()")
    print("in the box: moveTo %s, B's bag %s weapons, record %s, away %s, box %s items; A holds %s key items" % (tuple(m[:5]) + (ka_mid,)))
    puts0 = lua("B", "return coop8_kit_state().puts")
    print(lua("B", "coop8_kit_on_jump('load') coop8_kit.player = nil return 'a load we chose, standing in'"))
    time.sleep(5)
    held = lua("B", "local s = coop8_kit_state() return tostring(s.wanted) .. ' ' .. tostring(s.puts) .. ' ' .. weapons_in_bag() .. ' ' .. tostring(s.away)").split()
    h = held + ["?"] * 4
    print("5 s later: wanted %s, puts %s (was %s), bag %s weapons, away %s" % (h[0], h[1], puts0, h[2], h[3]))
    ok = (len(mid) == 5 and mid[0] == "true" and mid[1] == "0" and mid[2] == n0 and mid[3] == "true"
          and len(held) == 4 and held[0] == "true" and held[1] == puts0 and held[2] == "0" and ka_mid == ka)
    # the story giving the key items back, stood in for (moveFrom from a script crashed bot B): added to the bag again
    stored = lua("B", "local n = 0 for _ in pairs(coop8_items.keys.stored) do n = n + 1 end return n")
    lua("B", """local ids = {}
for id in pairs(coop8_items.keys.stored) do ids[#ids + 1] = id end
local once = false
re.on_pre_application_entry('UpdateBehavior', function()
    if once then return end
    once = true
    for _, id in ipairs(ids) do pcall(im.call, im, 'createAndAddItem', id, 1, 0, 0) end
end)
return #ids""")
    time.sleep(3)
    back = lua("B", "local n = 0 for _ in pairs(coop8_items.keys.stored) do n = n + 1 end return n .. ' ' .. keys_in_bag() .. ' ' .. T_IKEY").split()
    b = back + ["?"] * 3
    print("key items: %s noted as put in the box; given back: %s still noted, %s in B's bag, ikey lines sent %s" % (stored, b[0], b[1], b[2]))
    ok = ok and stored == kb and len(back) == 3 and back[0] == "0" and back[1] == kb and back[2] == "0"
    lua("B", "if T_SEND0 then coop8_send_event = T_SEND0 T_SEND0 = nil end return 'sender as it was'")
    r = subprocess.run([sys.executable, "-I", os.path.join(HERE, "load_slot.py"), "B", "3"], capture_output=True, text=True)
    print((r.stdout.strip().splitlines() or ["?"])[-1])
    after = []
    for _ in range(30):
        time.sleep(1)
        after = lua("B", "local s = coop8_kit_state() return tostring(s.applied) .. ' ' .. rec_weapons() .. ' ' .. weapons_in_bag() .. ' ' .. tostring(s.away)").split()
        if len(after) == 4 and after[0] == "true":
            break
    time.sleep(8)                                   # (the key items watcher's settle after a load)
    ka_after = lua("A", "return keys_in_bag()")
    a = after + ["?"] * 4
    print("after B's load: applied %s, record %s weapons, bag %s, away %s; A holds %s key items" % (tuple(a[:4]) + (ka_after,)))
    ok = ok and len(after) == 4 and after[0] == "true" and after[1] == n0 and after[2] == n0 and after[3] == "false" and ka_after == ka
    print(("PASS" if ok else "FAIL") + ": B's record kept its %s weapons while the story's box held them, nothing was put back meanwhile, A kept its %s key items" % (n0, ka))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
