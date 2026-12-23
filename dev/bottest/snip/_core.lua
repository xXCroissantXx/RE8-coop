-- _core.lua (dev only): the mold cores of Rose's castle here ("x y z broken updating", nearest to the player first; those at
-- the area's origin aren't placed yet), or CORE_DO = { x, z }: that one broken by its own order, as the end of her power does
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local me = B.player():call("get_Transform"):call("get_Position")
local out = {}
for _, c in ipairs(coop8_elements(scene:call("findComponents(System.Type)", sdk.typeof("app.PropsConfigure")))) do
    local g = c:call("get_GameObject")
    if g:call("get_Name"):find("sm80_445") then
        local p = g:call("get_Transform"):call("get_Position")
        if CORE_DO and math.abs(p.x - CORE_DO[1]) < 0.3 and math.abs(p.z - CORE_DO[2]) < 0.3 then
            CORE_DO = nil
            return "asked " .. tostring(pcall(function() c:call("get_order"):call("PropsBreakSet", true, true, false, false) end))
        end
        if math.abs(p.x) > 1 or math.abs(p.z) > 1 then
            out[#out + 1] = { (p - me):length(), string.format("%.2f %.2f %.2f %s %s", p.x, p.y, p.z, tostring(c:call("get_status"):get_field("Broken")),
                tostring(g:call("get_Update") == true and g:call("get_Draw") == true)) }
        end
    end
end
if CORE_DO then CORE_DO = nil return "no core there" end
table.sort(out, function(a, b) return a[1] < b[1] end)
for i, o in ipairs(out) do out[i] = o[2] end
return table.concat(out, string.char(10))
