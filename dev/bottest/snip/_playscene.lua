-- _playscene.lua (dev probe, CHANGES THE BOT'S STORY): ask the game to play scene PS_NAME (e.g. "c21e600_00") the way
-- coop8_story.lua replays a friend's scene: app.GameEventManager.requestPlayEventImpl(name, nil, false, nil), on the
-- manager whose folder holds that scene's GameEventSetting (else the first one found).
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local gems = scene:call("findComponents(System.Type)", sdk.typeof("app.GameEventManager")):get_elements()
local setting = scene:call("findGameObject(System.String)", PS_NAME)
local want = setting and safe(function() return setting:call("get_Folder"):call("get_Path") end)
local pick
for _, g in ipairs(gems) do
    local p = safe(function() return g:call("get_GameObject"):call("get_Folder"):call("get_Path") end)
    if want and p and want:sub(1, #p) == p then pick = g end
end
pick = pick or gems[1]
if not pick then return "no GameEventManager" end
local ok, err = pcall(pick.call, pick, "requestPlayEventImpl", PS_NAME, nil, false, nil)
return string.format("%d managers; scene object %s in %s; asked: ok=%s %s", #gems, tostring(setting ~= nil), tostring(want), tostring(ok), ok and "" or tostring(err))
