-- t_check_rules.lua (dev test): the world check's rules (coop8_check.lua): which kinds and fields are fixed and
-- whose value wins (progress wins; the host for back-and-forth states, a done-looking tree state over an untouched
-- one; after a drop-in the host's world; unknown kinds only reported), and when a fix may be made.
if not (coop8_check_class and coop8_check_winner) then return "FAIL: no rule functions" end
local PC, RB, IS = "app.SaveDataSection_PropsConfigure", "app.PhysicsRigidbody.SaveDataRigidbody", "app.Spawn.SaveDataSection_ItemSpawnInfo"
local DOOR, BT, ES = "app.SaveDataSection_Door", "app.SaveDataSection_PropsBehaviorTree", "app.Spawn.SaveDataSection_EnemySpawnInfo"
local function ctx(t) t = t or {} return { host = t.host == true, ours_untouched = t.ou == true, theirs_untouched = t.tu == true, baseline = t.base == true } end
local W = {   -- { kind, field, ours, theirs, ctx, want }
    { PC, "Broken", "0", "1", ctx(), "theirs" },
    { PC, "Broken", "1", "0", ctx(), "ours" },
    { PC, "GimmickProgress", "2", "3", ctx(), "theirs" },
    { IS, "ItemStackNum", "2", "0", ctx(), "theirs" },
    { DOOR, "InnerLock", "1", "0", ctx(), "theirs" },
    { DOOR, "FixedUntilPlayerApproachDoorStateHash", "474011919", "3232296810", ctx({ host = true }), "ours" },
    { DOOR, "FixedUntilPlayerApproachDoorStateHash", "474011919", "3232296810", ctx({ host = false }), "theirs" },
    { BT, "TreeInfo", "[{StateNameHash=1;}]", "[{StateNameHash=2;}]", ctx({ host = true, ou = true }), "theirs" },
    { BT, "TreeInfo", "[{StateNameHash=1;}]", "[{StateNameHash=2;}]", ctx({ host = false }), "theirs" },
    { PC, "Broken", "1", "0", ctx({ host = false, base = true }), "theirs" },
    { RB, "IsBroken", "0", "0", ctx(), "same" },
}
local C = {   -- { kind, field, want class }
    { ES, "Health", "report" },
    { "app.SaveDataSection_NewDlcThing", "Anything", "report" },
}
local bad, n = {}, 0
for _, c in ipairs(W) do
    n = n + 1
    local cl = coop8_check_class(c[1], c[2])
    local got = coop8_check_winner(cl, c[1], c[2], c[3], c[4], c[5])
    if got ~= c[6] then bad[#bad + 1] = string.format("%s.%s %s/%s -> %s (want %s, class %s)", c[1]:gsub("^app%.", ""), c[2], c[3], c[4], tostring(got), c[6], tostring(cl)) end
end
for _, c in ipairs(C) do
    n = n + 1
    local got = coop8_check_class(c[1], c[2])
    if got ~= c[3] then bad[#bad + 1] = string.format("class %s.%s = %s (want %s)", c[1], c[2], tostring(got), c[3]) end
end
-- when a fix may be made (Task 6): every reason alone, then all clear
if coop8_check_may_fix then
    local clear = { story_same = true, same_chapter = true, near_ours = false, near_friend = false, interacting = false,
        scene = false, loading = false, menu = false, own_change_t = -100, friend_change_t = -100, fixes_last_s = 0,
        fixed_count_60s = 0 }
    local function with(k, v) local t = {} for a, b in pairs(clear) do t[a] = b end t[k] = v return t end
    local M = { { "story_same", false, "story" }, { "same_chapter", false, "chapter" }, { "near_ours", true, "near" },
        { "near_friend", true, "near" }, { "interacting", true, "busy" }, { "scene", true, "scene" }, { "loading", true, "load" },
        { "menu", true, "menu" }, { "own_change_t", 95, "fresh" }, { "friend_change_t", 95, "fresh" },
        { "fixes_last_s", 4, "rate" }, { "fixed_count_60s", 3, "fight" } }
    for _, m in ipairs(M) do
        n = n + 1
        local ok, why = coop8_check_may_fix({}, 100, with(m[1], m[2]))
        if ok or why ~= m[3] then bad[#bad + 1] = string.format("may_fix %s=%s -> %s %s (want false %s)", m[1], tostring(m[2]), tostring(ok), tostring(why), m[3]) end
    end
    n = n + 1
    if coop8_check_may_fix({}, 100, clear) ~= true then bad[#bad + 1] = "may_fix all clear not true" end
end
return (#bad == 0 and ("PASS " .. n .. " cases") or ("FAIL " .. #bad .. " of " .. n .. ": " .. table.concat(bad, "; ")))
