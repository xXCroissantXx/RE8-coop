-- t_enemy_ids.lua (bot test, 2026-12-22): every enemy spawn point has its own name, however many share one in the level
-- ("em1510_SpawnInfo" 12 times in Shadows of Rose's village). The third and later ones all became "#2": the mod knew 17 of 33
-- there, and the others' enemies were each game's own. Pure rule, then live: as many names as spawn points.
-- The LAST of a name is "#2", as v0.5.19 had it: a friend on that version means the same enemy by it (review 2026-12-22).
local f = coop8_enemies_names
if type(f) ~= "function" then return "FAIL coop8_enemies_names missing" end
local function names(t) local k, b = {}, {} for i, x in ipairs(t) do k[i], b[i] = i, x end return table.concat(f(k, b), " ") end
local got = names({ "a", "b", "a", "a", "b", "a" })
if got ~= "a b a#3 a#4 b#2 a#2" then return "FAIL " .. got end
if names({ "a" }) ~= "a" or names({ "a", "a" }) ~= "a a#2" then return "FAIL one or two of a name" end
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local a = scene:call("findComponents(System.Type)", sdk.typeof("app.Spawn.EnemySpawnInfo"))
local all, names, most = 0, {}, 0
for _, i in ipairs(a and coop8_elements(a) or {}) do
    local g = i:call("get_GameObject")
    local id = tostring(g:call("get_Folder"):call("get_Name")) .. "/" .. g:call("get_Name")
    all, names[id] = all + 1, (names[id] or 0) + 1
    most = math.max(most, names[id])
end
local n = 0
for _ in pairs(coop8_enemies.live or {}) do n = n + 1 end
local info = string.format("%d spawn points, %d known to the mod, one name %d times (%s)", all, n, most, tostring(coop8_current_chapter()))
if n ~= all or type(f) ~= "function" then return "FAIL " .. info end
return "PASS " .. info
