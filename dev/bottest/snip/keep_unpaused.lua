-- keep_unpaused.lua (bot harness, dev only): close this copy's pause menu whenever it opens, with no key press.
-- A bot window that loses focus or is minimized pauses the game (2026-11-29: bot B sat on "Pause Menu" and no
-- clip changed). The pause menu asks GUIManager.isInputRequested(343557386 = cancel, GUIPauseMenu) every frame
-- (hash logged 2026-11-29 from a real Escape); the answer is true once, at most every 2 s, while it is open.
-- bot.unpause.on = false switches it off; bot.unpause.closed counts closes.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local CANCEL = 343557386
bot.unpause = bot.unpause or { on = true, closed = 0, want = false, t = 0 }
local U = bot.unpause
U.on = true
if not bot.unpause_hooked then
    bot.unpause_hooked = true
    for _, m in ipairs(sdk.find_type_definition("app.GUIManager"):get_methods()) do
        if m:get_name() == "isInputRequested" and #(m:get_param_types() or {}) == 3 then
            sdk.hook(m, function(args)
                local s = thread.get_hook_storage()
                s.h = sdk.to_int64(args[3]) & 0xFFFFFFFF
                s.d = args[4]
            end, function(ret)
                local ok, r = pcall(function()
                    local u = bot.unpause
                    if not (u and u.on and u.want) then return nil end
                    local s = thread.get_hook_storage()
                    if s.h ~= CANCEL then return nil end
                    local o = s.d and sdk.to_managed_object(s.d)
                    if not o or o:get_type_definition():get_full_name() ~= "app.GUIPauseMenu" then return nil end
                    u.want = false
                    u.closed = u.closed + 1
                    return sdk.to_ptr(1)
                end)
                if ok and r then return r end
                return ret
            end)
        end
    end
end
re.on_frame(function()
    if bot.unpause ~= U or not U.on then return end
    local now = os.clock()
    if now - U.t < 2.0 then return end
    U.t = now
    local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
    local arr = safe(scene.call, scene, "findComponents(System.Type)", sdk.typeof("app.GUIPauseMenu"))
    for _, c in ipairs(arr and (safe(arr.get_elements, arr) or {}) or {}) do
        local go = safe(c.call, c, "get_GameObject")
        if go and safe(go.call, go, "get_DrawSelf") then U.want = true end
    end
end)
return "keeping unpaused"
