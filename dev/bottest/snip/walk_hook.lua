-- The bot's legs (dev only): while BOT_WALK.on, the player's input updater answers the walk stick with BOT_WALK.force
-- and BOT_WALK.dir. Ids traced 2026-11-27: getStickForce 3545091776, getStickDirection 2111799194 ("Walk").
_G.BOT_WALK = _G.BOT_WALK or { on = false, force = 0, dir = 0, hits = 0 }
if not _G.BOT_WALK_HOOKED then
  _G.BOT_WALK_HOOKED = true
  local td = sdk.find_type_definition("app.Input.InputUpdater")
  local function hook(name, want, field)
    local m = td:get_method(name)
    local mine = false
    sdk.hook(m, function(args)
      mine = _G.BOT_WALK.on and (sdk.to_int64(args[3]) & 0xFFFFFFFF) == want
    end, function(r)
      if mine then mine = false _G.BOT_WALK.hits = _G.BOT_WALK.hits + 1 return sdk.float_to_ptr(_G.BOT_WALK[field]) end
      return r
    end)
  end
  hook("getStickForce", 3545091776, "force")
  hook("getStickDirection", 2111799194, "dir")
end
return "walk hooks in"
