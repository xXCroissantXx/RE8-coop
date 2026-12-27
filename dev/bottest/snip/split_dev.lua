-- split_dev.lua (dev): two stand-in controllers (16 and 17) in place of the connected ones; SD.hold[16] = { b = buttons, x, y, rx, ry }
SD = SD or { hold = {}, dev = {}, out = {} }
for _, i in ipairs({ 16, 17 }) do
    if not SD.dev[i] then SD.dev[i] = sdk.create_instance("via.hid.GamePadDevice", true) SD.dev[i]:add_ref_permanent() end
end
function SD.list() local t = {} for i, d in pairs(SD.dev) do if not SD.out[i] then t[i] = d end end return t end
coop8_split.test_devices = SD.list()
if not SD.hooked then
    SD.hooked = true
    re.on_pre_application_entry("UpdateBehavior", function()
        for i, d in pairs(SD.dev) do
            local h = SD.hold[i] or {}
            d:call("set_Button", h.b or 0)
            for _, s in ipairs({ "set_AxisL", "set_RawAxisL" }) do d:call(s, Vector2f.new(h.x or 0, h.y or 0)) end
            for _, s in ipairs({ "set_AxisR", "set_RawAxisR" }) do d:call(s, Vector2f.new(h.rx or 0, h.ry or 0)) end
            for _, s in ipairs({ "set_AnalogL" }) do d:call(s, h.l or 0.0) end
        end
    end)
end
return "stand-ins"
