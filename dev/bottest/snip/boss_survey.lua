-- boss_survey.lua (dev): the chapter's bosses: their spawn points (all of them, loaded or not yet out) and the story flows that run a battle, with their steps
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
local BOSS = { em1230 = "Dimitrescu", em1260 = "daughter", em1261 = "daughter", em1300 = "Moreau", em1301 = "Moreau", em1302 = "Moreau", em1060 = "Urias", em1061 = "Urias armour",
  em1040 = "Sturm", em1310 = "Heisenberg", em1320 = "Miranda", em1370 = "Angie", em1380 = "baby", em1000 = "Lady D" }
local o = {}
for _, s in ipairs(B.find_all("app.Spawn.EnemySpawnInfo")) do
    local go = s:call("get_GameObject") local n = go:call("get_Name")
    local b = BOSS[n:sub(1, 6)]
    if b then
        local p = go:call("get_Transform"):call("get_Position") local f = go:call("get_Folder")
        o[#o + 1] = string.format("%s: %s/%s at %.1f,%.1f,%.1f out=%s done=%s", b, f and f:call("get_Name") or "?", n, p.x, p.y, p.z, tostring(safe(s.call, s, "get_isSpawned")), tostring(safe(s.call, s, "get_isCompleted")))
    end
end
table.sort(o)
local fl = {}
for _, c in ipairs(B.find_all("app.LevelFlowController")) do
    local n = c:call("get_GameObject"):call("get_Name")
    local t = c:get_field("FSM")
    local steps, act = {}, {}
    pcall(function()
        for _, nd in ipairs(t:get_tree(0):get_tree_object():get_nodes()) do
            local nn = nd:get_full_name() steps[#steps + 1] = nn
            for _, a in ipairs(nd:get_actions() or {}) do
                local tn = a:get_type_definition():get_full_name()
                if tn:find("Battle") or tn:find("EnemyDead") or tn:find("Spawn") then act[#act + 1] = nn .. ":" .. tn:gsub("^app%.", "") end
            end
        end
    end)
    if n:find("Boss") or n:find("Battle") or n:find("_Main") or #act > 0 then
        fl[#fl + 1] = "FLOW " .. n .. " now=" .. tostring(coop8_story_flows()[n]) .. " steps=" .. table.concat(steps, ",") .. " " .. table.concat(act, " ")
    end
end
table.sort(fl)
return table.concat(o, "\n") .. "\n" .. table.concat(fl, "\n")
