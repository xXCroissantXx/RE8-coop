-- t_drop_recv.lua (dev test): the friend's discarded item ("idrop <token> <item> <count> <x> <y> <z> <chapter>") arrives
-- here. "idropok <token> got" goes back at once (it's ours to place from then on); then on our ground at their spot when
-- this game can drop it there (same chapter, the spot within 30 m, one area's enemy-drop pool with an unused one);
-- otherwise in our bag; refused (sent back to them) when it isn't a supply or our bag has no room. Each case wants one
-- "got" and one final "idropok <token> ground|bag|back", and the bag / ground to show it; a token seen before gets
-- nothing. Cases (slot 3, village start: herbs are in the drop pool, handgun ammo isn't):
--   herb near -> ground (a new pickup of 2 herbs at the spot); ammo near -> bag; ammo 50 m away -> bag; herb, another
--   chapter -> bag; a key item -> back; the ammo's token again -> nothing; ammo with a full bag (coop8_items_test_full)
--   -> back.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
if not (coop8_items_pool_free and coop8_items_drops and coop8_items_chapter) then return "FAIL: no drop functions" end
local function deliver(text) for _, h in ipairs(coop8_event_handlers or {}) do pcall(h, text) end end
local function total(id)
    local inv = sdk.get_managed_singleton("app.InventoryManager"):call("get_activeInventory")
    return inv:call("getTotalStackSize", id, true, false)
end
local function pickups(at, r)
    local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    local out = {}
    for _, c in ipairs(scene:call("findComponents(System.Type)", sdk.typeof("app.InteractItemGet")):get_elements()) do
        local go = c:call("get_GameObject")
        local p = safe(function() return go:call("get_Transform"):call("get_Position") end)
        if p and (p.x - at.x) ^ 2 + (p.z - at.z) ^ 2 < r * r then
            local w = safe(function() return c:get_field("ItemCore"):call("get_work") end)
            out[go:get_address()] = string.format("%s x%s", tostring(w and w:get_field("ItemID")), tostring(w and w:get_field("StackSize")))
        end
    end
    return out
end
local p = sdk.get_managed_singleton("app.PropsManager"):get_field("<Player>k__BackingField")
local tr = p:call("get_Transform")
local pos, q = tr:call("get_Position"), tr:call("get_Rotation")
local fx, fz = 2 * (q.x * q.z + q.w * q.y), 1 - 2 * (q.x * q.x + q.y * q.y)
local l = math.sqrt(fx * fx + fz * fz)
local side = (math.random() - 0.5) * 1.6       -- a new spot each run (runs leave their herbs lying)
local near = { x = pos.x + fx / l * 1.2 + fz / l * side, y = pos.y + 0.05, z = pos.z + fz / l * 1.2 - fx / l * side }
local chapter = coop8_items_chapter()
local HERB, AMMO, KEY = 1166469749, 1179972000, 2501715407
local base = string.format("%x", math.random(0x100000, 0xFFFFFF))
local function line(tok, id, n, at, ch) return string.format("idrop %s%s %d %d %.2f %.2f %.2f %s", base, tok, id, n, at.x, at.y, at.z, ch or chapter) end
local CASES = {
    { tok = "a1", id = HERB, n = 2, at = near, want = "ground" },
    { tok = "a2", id = AMMO, n = 7, at = near, want = "bag" },
    { tok = "a3", id = AMMO, n = 5, at = { x = near.x + 50, y = near.y, z = near.z }, want = "bag" },
    { tok = "a4", id = HERB, n = 1, at = near, ch = "Chapter9_9", want = "bag" },
    { tok = "a5", id = KEY, n = 1, at = near, want = "back" },
    { tok = "a2", id = AMMO, n = 7, at = near, want = nil },                 -- the same token again: nothing
    { tok = "a6", id = AMMO, n = 3, at = near, want = "back", full = true },
}
local ME = { i = 0, notes = {}, ok = true, sent = {} }
TDR = ME
local orig = coop8_send_event
coop8_send_event = function(t)
    if type(t) == "string" and t:find("^idropok ") then ME.sent[#ME.sent + 1] = t end
    return orig(t)
end
local function start(i)
    local c = CASES[i]
    ME.i, ME.t = i, os.clock()
    ME.before = { [HERB] = total(HERB), [AMMO] = total(AMMO), [KEY] = total(KEY) }
    ME.ground_before = pickups(c.at, 0.8)
    ME.sent_before = #ME.sent
    coop8_items_test_full = c.full or nil
    deliver(line(c.tok, c.id, c.n, c.at, c.ch))
end
re.on_frame(function()
    if TDR ~= ME or ME.result then return end
    local now = os.clock()
    local c = CASES[ME.i]
    if not c then start(1) return end
    if now - ME.t < 4.0 then return end
    local finals, gots = {}, 0
    for k = ME.sent_before + 1, #ME.sent do
        if ME.sent[k]:find(" got$") then gots = gots + 1 else finals[#finals + 1] = ME.sent[k] end
    end
    local want_line = c.want and ("idropok " .. base .. c.tok .. " " .. c.want) or nil
    local got_bag = total(c.id) - ME.before[c.id]
    local new_ground = {}
    for addr, what in pairs(pickups(c.at, 0.8)) do if not ME.ground_before[addr] then new_ground[#new_ground + 1] = what end end
    local ok
    if c.want == "ground" then
        ok = gots == 1 and #finals == 1 and finals[1] == want_line and #new_ground == 1 and new_ground[1] == (c.id .. " x" .. c.n) and got_bag == 0
    elseif c.want == "bag" then ok = gots == 1 and #finals == 1 and finals[1] == want_line and got_bag == c.n
    elseif c.want == "back" then ok = gots == 1 and #finals == 1 and finals[1] == want_line and got_bag == 0
    else ok = gots == 0 and #finals == 0 and got_bag == 0 end
    ME.notes[#ME.notes + 1] = string.format("%s %d x%d -> %s (got %d, answer %s, bag %+d, new on the ground: %s)", c.tok, c.id, c.n,
        ok and "ok" or "WRONG", gots, table.concat(finals, ","), got_bag, table.concat(new_ground, ","))
    ME.ok = ME.ok and ok
    if ME.i < #CASES then start(ME.i + 1) return end
    coop8_items_test_full = nil
    if coop8_send_event ~= orig then coop8_send_event = orig end
    ME.result = (ME.ok and "PASS " or "FAIL ") .. table.concat(ME.notes, " | ")
end)
return "running: " .. #CASES .. " cases, 4 s each"
