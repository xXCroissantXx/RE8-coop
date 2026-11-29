-- nk_confirm.lua (bot harness, dev only): answer the "press F to continue" screen with NO keys for up to 180 s, for a
-- load that something else started (tps_continue.py: the main menu's own Continue). The same answer and the same hook
-- as load_nokeys.lua (GUIManager.isInputRequested(confirm 3786011693, GUISceneLoading) -> true once every 2 s while
-- that screen asks); the hook is put in here when no load_nokeys.lua ran in this game yet (same bot.nk_hooked flag).
local CONFIRM = 3786011693
bot = bot or {}
if not bot.nk_hooked then
    bot.nk_hooked = true
    local td = sdk.find_type_definition("app.GUIManager")
    for _, m in ipairs(td:get_methods()) do
        if m:get_name() == "isInputRequested" and #(m:get_param_types() or {}) == 3 then
            sdk.hook(m, function(args)
                local s = thread.get_hook_storage()
                s.h = sdk.to_int64(args[3]) & 0xFFFFFFFF
                s.d = args[4]
            end, function(ret)
                local ok, r = pcall(function()
                    local n = bot.nk
                    if not n or n.phase ~= "fscreen" then return nil end
                    local s = thread.get_hook_storage()
                    local o = s.d and sdk.to_managed_object(s.d)
                    local tn = o and o:get_type_definition():get_full_name() or "?"
                    if tn ~= "app.GUISceneLoading" then return nil end
                    n.asked[s.h] = (n.asked[s.h] or 0) + 1
                    if s.h == CONFIRM and n.want_confirm then
                        n.want_confirm = false
                        n.answered = n.answered + 1
                        return sdk.to_ptr(1)
                    end
                    return nil
                end)
                if ok and r then return r end
                return ret
            end)
        end
    end
end
local NK = { phase = "fscreen", asked = {}, answered = 0, t = os.clock() }
bot.nk = NK
re.on_frame(function()
    if bot.nk ~= NK or NK.phase ~= "fscreen" then return end
    local now = os.clock()
    local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
    -- in the game: the transition is over (after a first look, so a load that hasn't begun isn't taken for done)
    if now - NK.t > 5 and stm and stm:call("get_isRunningTransition") == false then NK.phase = "done" return end
    if now - (NK.ask_t or 0) > 2.0 then NK.ask_t = now NK.want_confirm = true end
    if now - NK.t > 180 then NK.phase = "done" end
end)
return "confirm armed"
