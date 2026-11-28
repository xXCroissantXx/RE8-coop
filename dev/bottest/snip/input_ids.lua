_G.BOT_IN = _G.BOT_IN or { seen = {} }
if not _G.BOT_IN_HOOKED then
  _G.BOT_IN_HOOKED = true
  local td = sdk.find_type_definition("app.Input.InputUpdater")
  for _, name in ipairs({ "getStickForce", "getStickValue", "getStickDirection", "getStickDirectionVec" }) do
    local m = td:get_method(name)
    sdk.hook(m, function(args)
      local id = sdk.to_int64(args[3]) & 0xFFFFFFFF
      local k = name .. ":" .. id
      _G.BOT_IN.seen[k] = (_G.BOT_IN.seen[k] or 0) + 1
    end, function(r) return r end)
  end
end
local o = {}
for k, v in pairs(_G.BOT_IN.seen) do o[#o+1] = k .. "=" .. v end
table.sort(o)
return table.concat(o, " ")
