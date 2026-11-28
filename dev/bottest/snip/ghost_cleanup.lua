-- remove friend bodies / weapon copies left by earlier loads of the scripts (keeps the current ones)
local keep = {}
local root = coop8_ghost_body and coop8_ghost_body()
if root then
  keep[root:get_address()] = true
  local ch = root:call("get_Transform"):call("get_Child")
  while ch do keep[ch:call("get_GameObject"):get_address()] = true ch = ch:call("get_Next") end
end
local F = coop8_weapons and coop8_weapons.F
if F and F.go then keep[F.go:get_address()] = true end
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local n, kept = 0, 0
for _, tn in ipairs({ "via.render.Mesh", "via.Transform" }) do
  for _, c in ipairs(scene:call("findComponents(System.Type)", sdk.typeof(tn)):get_elements()) do
    local go = c:call("get_GameObject")
    local name = go and go:call("get_Name") or ""
    if name:find("^coop8_friend") then
      if keep[go:get_address()] then kept = kept + 1
      else pcall(go.call, go, "destroy", go) n = n + 1 end
    end
  end
end
return "removed " .. n .. ", kept " .. kept
