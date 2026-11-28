-- vpad.lua (bot harness, dev only): a virtual controller for the test copies, ported from Molded Together's RE7
-- bot suite (local/bottest/vpad.lua). vpress("Decide", frames) presses a button through the game's own pad:
-- app.HIDPad bit flags (1 << app.PadButton value; Decide 19, Cancel 20, LeftUp 1, LeftDown 3 in RE8 1.2.3.9), set
-- right after app.HIDPad.updateButton computes them, so menus see an ordinary press. No window focus needed.
if not _G.VPAD then
    local V = { queue = {}, cur = nil, release = 0, presses = 0 }
    _G.VPAD = V
    local bt = sdk.find_type_definition("app.PadButton")
    V.btn = function(name)
        local f = bt:get_field(name)
        local v = f and f:get_data(nil)
        return v and v:get_field("V")
    end
    sdk.hook(sdk.find_type_definition("app.HIDPad"):get_method("updateButton"),
        function(args) V.this = sdk.to_managed_object(args[2]) end,
        function(ret)
            local p, c = V.this, V.cur
            if p then
                if c then
                    p:set_field("_ButtonDown", p:get_field("_ButtonDown") | c.mask)
                    if c.first then p:set_field("_ButtonTrigger", p:get_field("_ButtonTrigger") | c.mask) end
                elseif V.release ~= 0 then
                    p:set_field("_ButtonRelease", p:get_field("_ButtonRelease") | V.release)
                end
            end
            return ret
        end)
    re.on_frame(function()
        if V.cur then
            V.cur.n = V.cur.n - 1
            V.cur.first = false
            if V.cur.n <= 0 then V.release = V.cur.mask V.cur = nil V.gap = 4 V.presses = V.presses + 1 end
        elseif V.release ~= 0 then
            V.release = 0
        elseif (V.gap or 0) > 0 then
            V.gap = V.gap - 1
        elseif #V.queue > 0 then
            V.cur = table.remove(V.queue, 1)
            V.cur.first = true
        end
    end)
end
function vpress(name, frames)
    local b = _G.VPAD.btn(name)
    if b == nil then return false end
    table.insert(_G.VPAD.queue, { mask = 1 << b, n = frames or 3 })
    return true
end
return "vpad ready"
