-- t_jack_prop.lua (dev test, instant, at the kicked barricade sm83_252 in the village): the prop whose event has our
-- player is the set model its controller is under (sm83_252.../InteractEvent/PlayerControl), not whatever stands
-- within half a metre of the controller (review 2026-12-02: stacked drawers would each take the one opened as theirs,
-- and a passage next to a prop could go out shut). Not under a set model (our player itself): none.
local f = coop8_gimmicks_jack_prop
if not f then return "FAIL coop8_gimmicks_jack_prop missing" end
local name = "sm83_252_WoodBaricade_00_Break3_00"
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local go = scene:call("findGameObject(System.String)", name)
if not go then return "SKIP setup: no " .. name .. " here" end
local function child(g, n)
    local ch = g:call("get_Transform"):call("get_Child")
    while ch do
        local cg = ch:call("get_GameObject")
        if cg:call("get_Name") == n then return cg end
        ch = ch:call("get_Next")
    end
    return nil
end
local ev = child(go, "InteractEvent")
local ctl = ev and child(ev, "PlayerControl")
if not ctl then return "SKIP setup: no InteractEvent/PlayerControl under " .. name end
local p = go:call("get_Transform"):call("get_Position")
local want = string.format("%s@%.1f,%.1f,%.1f#L", name, p.x, p.y, p.z)
local got, mine = f(ctl), f(B.player())
return ((got == want and mine == nil) and "PASS" or "FAIL") .. " its controller -> " .. tostring(got) .. " (want " .. want
    .. "); our player -> " .. tostring(mine) .. " (want nil)"
