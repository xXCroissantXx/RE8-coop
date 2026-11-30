-- t_cage_resync.lua (dev test): every cage broken in this game is in the state sent to a friend who (re)joins
-- (coop8_resync_providers). Needs a broken cage spot here (after t_cage_send / t_cage_recv), else SKIP.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
local broken = {}
for _, s in ipairs(B.find_all("app.Spawn.PropsSpawnInfo") or {}) do
    local go = s:call("get_GameObject")
    local name = go:call("get_Name")
    if name:find("HangingCage") and safe(s.get_field, s, "PastSpawnItem") == true then
        broken[#broken + 1] = go:call("get_Folder"):call("get_Name") .. "/" .. name
    end
end
if #broken == 0 then return "SKIP setup: no broken cage here" end
local lines = {}
for _, p in ipairs(coop8_resync_providers or {}) do
    local ok, r = pcall(p)
    if ok and type(r) == "table" then for _, l in ipairs(r) do lines[l] = true end end
end
local missing = {}
for _, id in ipairs(broken) do if not lines["cage " .. id] then missing[#missing + 1] = id end end
return (#missing == 0 and "PASS" or "FAIL") .. string.format(" %d broken cage(s) here, %d missing from the resync state%s", #broken, #missing,
    #missing > 0 and (": " .. table.concat(missing, ", ")) or "")
