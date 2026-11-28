-- Read-only: folders under the chapter root (each chapter is a folder; inactive = not loaded), and
-- SceneTransitionManager's chapter fields.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local out = {}
local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
for _, n in ipairs({ "<CurrentChapter>k__BackingField", "<TargetChapter>k__BackingField", "TransitionTarget", "CurrentChapterFolderPath", "<CurrentView>k__BackingField" }) do
    out[#out + 1] = n .. " = " .. tostring(safe(stm.get_field, stm, n))
end
local me = B.player()
local f = me:call("get_Folder")                       -- .../ChapterTPS/Chapter1/c01_Player/pl1000
local root = f:call("get_Parent"):call("get_Parent"):call("get_Parent")   -- ChapterTPS
out[#out + 1] = "root: " .. tostring(root:call("get_Path"))
local function list(folder, depth, max)
    local en = safe(folder.call, folder, "get_Folders")
    if not en or not pcall(en.call, en, ".ctor", 0) then return end
    local ok, more = pcall(sdk.call_object_func, en, "MoveNext")
    local guard = 0
    while ok and more and guard < 300 do
        guard = guard + 1
        local c = en:get_field("<>2__current")
        if c then
            out[#out + 1] = string.rep("  ", depth) .. tostring(c:call("get_Name")) .. " active=" .. tostring(safe(c.call, c, "get_Active"))
            if depth < max then list(c, depth + 1, max) end
        end
        ok, more = pcall(sdk.call_object_func, en, "MoveNext")
    end
end
list(root, 0, 0)
return table.concat(out, "\n")
