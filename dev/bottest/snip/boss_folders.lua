-- boss_folders.lua (dev): folders (with their switch) whose name matches FOLD, and what a flow's steps switch on (FLOWN)
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
local sc = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local o = {}
local function walk(f, d, path)
  while f do
    local n = tostring(f:call('get_Name'))
    if n:find(FOLD) then o[#o + 1] = path .. "/" .. n .. " active=" .. tostring(safe(f.call, f, 'get_Active')) .. " standby=" .. tostring(safe(f.call, f, 'get_Standby')) end
    local ch = safe(f.call, f, 'get_Child')
    if ch and d < 10 then walk(ch, d + 1, path .. "/" .. n) end
    f = safe(f.call, f, 'get_Next')
  end
end
walk(sc:call('get_FirstFolder'), 0, "")
for _, c in ipairs(B.find_all("app.LevelFlowController")) do
  if c:call("get_GameObject"):call("get_Name") == FLOWN then
    for _, nd in ipairs(c:get_field("FSM"):get_tree(0):get_tree_object():get_nodes()) do
      local a = {} for _, x in ipairs(nd:get_actions() or {}) do a[#a + 1] = x:get_type_definition():get_full_name():gsub("^app%.", "") end
      local e = {} pcall(function() for _, x in ipairs(nd:get_transitions() or {}) do e[#e + 1] = tostring(x:get_full_name()) end end)
      o[#o + 1] = "node " .. nd:get_full_name() .. ": " .. table.concat(a, " ") .. " -> " .. table.concat(e, ",")
    end
  end
end
return table.concat(o, "\n")
